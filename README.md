# Docker and Jenkins project

A Jenkins pipeline that builds a Docker image for `sum.py`, tests it, scans it and publishes it on DockerHub after each `git push`.

```mermaid
flowchart LR
    A[git push] --> B[Build] --> C[Run] --> D[Test] --> E[Security Scan] --> F[Deploy] --> G[(DockerHub)]
    D -- a test fails --> X[Stop: nothing is deployed]
    F --> Z[Stop and remove the container]
    X --> Z
```

## Files

| File | Role |
|---|---|
| `sum.py` | Adds two numbers given as arguments |
| `Dockerfile` | Image that runs `sum.py` |
| `test_variables.txt` | Test values: number 1, number 2, expected sum |
| `Jenkinsfile` | The pipeline |
| `jenkins/Dockerfile` | Jenkins image with the Docker command-line tool |

## Part 1: Docker

**Question 1.** See `Dockerfile`. `tail -f /dev/null` never ends, so the container stays running and Jenkins can use `docker exec` on it.

**Question 2.** Build the image:

```
docker build -t sum-python .
```

**Question 3.** Run the script with two numbers (displays `15.0`):

```
docker run -it --rm sum-python python /app/sum.py 5 10
```

## Part 2: Pipeline

| Stage | What it does |
|---|---|
| Build | Builds the image, tagged with the build number |
| Run | Starts the container and stores its ID in `CONTAINER_ID` |
| Test | Checks the 6 sums of `test_variables.txt` and 3 invalid inputs, then publishes a JUnit report |
| Security Scan | Scans the image with Trivy and archives the report |
| Deploy | Pushes the image to DockerHub, with the build number and `latest` as tags |
| Post | Always stops and removes the container |

## Choices

- **Correction in `sum.py`:** in the project document, the second `sys.exit(1)` is outside the `except` block, so the script always stops before the calculation. It is now inside the block.
- **`sh` instead of `bat`:** Jenkins runs in a Linux container, where Windows batch commands do not exist.
- **Access to Docker:** the Jenkins container uses the Docker engine of the host through `/var/run/docker.sock`. This gives Jenkins full control of Docker, which is acceptable on a personal computer but not on a shared server.
- **Decimal numbers:** Python gives `3.3000000000000003` for `1.1 + 2.2`. The test still passes because `toFloat()` rounds to about 7 significant digits.
- **Credentials:** the DockerHub token is stored in Jenkins, never in the code.
- **Non-root user:** the script runs as `appuser`, to limit the damage if the container is attacked.
- **Security scan:** it informs but does not block, because the base image is imposed by the project. The Trivy version is fixed at 0.69.3 because versions 0.69.4 to 0.69.6 were compromised in March 2026.
