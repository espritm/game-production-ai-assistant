"""Trusted hosted controller. Never checks out or executes pull-request code."""
import json
import os
import re
import sys
import time
import urllib.request
from pathlib import Path

SOURCE = "espritm/game-production-ai-assistant"
CONTROL = "espritm/gpaa-unreal-builds"
CONTEXT = "Unreal PR validation"


def api(repository, path, token, body=None):
    request = urllib.request.Request(
        f"https://api.github.com/repos/{repository}/{path}",
        data=None if body is None else json.dumps(body).encode(),
        headers={"Authorization": f"Bearer {token}", "Accept": "application/vnd.github+json",
                 "X-GitHub-Api-Version": "2022-11-28", "Content-Type": "application/json"},
        method="GET" if body is None else "POST",
    )
    with urllib.request.urlopen(request, timeout=60) as response:
        data = response.read()
        return json.loads(data) if data else None


def validate_pr(pr, expected_sha):
    if not re.fullmatch(r"[0-9a-f]{40}", expected_sha):
        raise ValueError("An exact reviewed head SHA is required.")
    if pr["state"] != "open" or pr["draft"]:
        raise ValueError("PR must be open and ready for review.")
    if pr["base"]["repo"]["full_name"] != SOURCE or pr["base"]["ref"] not in ("main", "dev"):
        raise ValueError("PR must target main or dev in the source repository.")
    if pr["head"]["sha"] != expected_sha:
        raise ValueError("PR changed since review; review the new commit before retrying.")
    if pr["mergeable"] is not True or not re.fullmatch(r"[0-9a-f]{40}", pr.get("merge_commit_sha") or ""):
        raise ValueError("PR merge result is unavailable or has conflicts.")
    return pr["merge_commit_sha"], pr["base"]["sha"]


def run_succeeded(run):
    return run["status"] == "completed" and run["conclusion"] == "success"


def required_checks_passed(jobs, mode):
    expected = {"validate": {"Independently verify reviewed PR before assigning a private runner"}}
    if mode == "pr":
        steps = {"Build exact merge result", "Native tests on packaged plugin", "HTTP shutdown acceptance",
                 "Startup and one-minute indexing acceptance", "Distribution policy negative tests"}
        expected.update({f"UE {engine} build and acceptance": steps for engine in ("5.6", "5.8")})
    else:
        expected = {"validate": {"Verify tag and main ancestry without running source scripts"},
                    "build-and-publish": {"Build and test both supported engines and assemble Fab dossier",
                                          "Publish complete release after all tests pass"}}
    for name, steps in expected.items():
        matches = [job for job in jobs if job["name"] == name]
        if len(matches) != 1 or matches[0]["conclusion"] != "success":
            return False
        results = {step["name"]: step["conclusion"] for step in matches[0].get("steps", [])}
        if any(results.get(step) != "success" for step in steps):
            return False
    return True


def read_pr(number, token):
    for attempt in range(7):
        pr = api(SOURCE, f"pulls/{number}", token)
        if pr["mergeable"] is not None or attempt == 6:
            return pr
        time.sleep(5)


def summary(run, jobs):
    lines = ["## Unreal validation", f"[Private build execution]({run['html_url']})",
             f"Result: **{run['conclusion'] or run['status']}**", "", "| Job / check | Result |", "|---|---|"]
    for job in jobs:
        lines.append(f"| {job['name']} | {job['conclusion'] or job['status']} |")
        for step in job.get("steps", []):
            if not step["name"].startswith(("Set up", "Post ", "Complete job")):
                lines.append(f"| ↳ {step['name']} | {step['conclusion'] or step['status']} |")
    return "\n".join(lines) + "\n"


def main(mode):
    if os.environ.get("GITHUB_REF") != "refs/heads/main" and mode == "pr":
        raise ValueError("PR validation must be dispatched from trusted main.")
    dispatch_token = os.environ["BUILD_DISPATCH_TOKEN"]
    source_token = os.environ["GITHUB_TOKEN"]
    request_id = f"{os.environ['GITHUB_RUN_ID']}-{os.environ['GITHUB_RUN_ATTEMPT']}"
    source_run = f"https://github.com/{SOURCE}/actions/runs/{os.environ['GITHUB_RUN_ID']}"
    sha = os.environ["SOURCE_SHA"]
    if not re.fullmatch(r"[0-9a-f]{40}", sha):
        raise ValueError("Invalid source SHA.")
    pr_number = os.environ.get("PR_NUMBER", "")
    status_written = False
    status_shas = [sha]
    run = None

    def status(state, description):
        for target in status_shas:
            api(SOURCE, f"statuses/{target}", source_token,
                {"state": state, "context": CONTEXT, "description": description, "target_url": source_run})

    try:
        if mode == "pr":
            if not re.fullmatch(r"[1-9][0-9]*", pr_number):
                raise ValueError("Invalid PR number.")
            pr = read_pr(pr_number, source_token)
            merge_sha, base_sha = validate_pr(pr, sha)
            status_shas = list(dict.fromkeys([sha, merge_sha]))
            inputs = {"pr_number": pr_number, "source_sha": sha, "merge_sha": merge_sha,
                      "base_sha": base_sha, "request_id": request_id}
            workflow = "pr-validation.yml"
            status("pending", "Reviewed commit: Unreal 5.6 / 5.8 build and tests requested")
            status_written = True
        elif mode == "release":
            inputs = {"source_tag": os.environ["RELEASE_TAG"], "source_sha": sha, "request_id": request_id}
            workflow = "release.yml"
        else:
            raise ValueError("Unknown mode.")
        dispatched = api(CONTROL, f"actions/workflows/{workflow}/dispatches", dispatch_token,
                         {"ref": "main", "inputs": inputs, "return_run_details": True})
        run_id = dispatched["workflow_run_id"]
        print("Private validation requested; waiting for its actual result.", flush=True)
        deadline = time.monotonic() + 105 * 60
        while time.monotonic() < deadline:
            run = api(CONTROL, f"actions/runs/{run_id}", dispatch_token)
            if run and run["status"] == "completed":
                break
            time.sleep(20)
        if not run or run["status"] != "completed":
            with Path(os.environ["GITHUB_STEP_SUMMARY"]).open("a", encoding="utf-8") as file:
                file.write(f"## Outcome unknown\n[Private execution](https://github.com/{CONTROL}/actions/runs/{run_id})\n"
                           "The controller timed out; the private run is NOT cancelled and may still publish. Inspect it before retrying.\n")
            raise RuntimeError("Private execution outcome unknown; inspect it before retrying.")
        jobs = api(CONTROL, f"actions/runs/{run_id}/attempts/{run['run_attempt']}/jobs?per_page=100", dispatch_token)["jobs"]
        with Path(os.environ["GITHUB_STEP_SUMMARY"]).open("a", encoding="utf-8") as file:
            file.write(summary(run, jobs))
        if not run_succeeded(run) or not required_checks_passed(jobs, mode):
            raise RuntimeError("Private build/tests/publication failed. See the execution summary.")
        if mode == "pr":
            current_merge, current_base = validate_pr(read_pr(pr_number, source_token), sha)
            if (current_merge, current_base) != (merge_sha, base_sha):
                raise RuntimeError("Base or merge result changed; rerun validation on the updated PR.")
            status("success", "Unreal 5.6 / 5.8 builds and acceptance tests passed")
        print("Private execution completed successfully.", flush=True)
    except Exception:
        if status_written:
            status("failure", "Unreal validation failed or became stale; inspect the hosted workflow")
        raise


if __name__ == "__main__":
    main(sys.argv[1])
