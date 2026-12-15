# Official Python image required by the project
FROM python:3.13.0-alpine3.20

# Copy the script into /app
WORKDIR /app
COPY sum.py /app/sum.py

# Run as a normal user instead of root
RUN adduser -D appuser
USER appuser

# Keep the container running so Jenkins can use "docker exec"
CMD ["tail", "-f", "/dev/null"]
