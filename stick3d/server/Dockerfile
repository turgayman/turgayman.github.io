FROM python:3.12-slim
WORKDIR /app
COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt
COPY relay.py .
ENV PORT=8080 DATA=/data
EXPOSE 8080
CMD ["python3", "relay.py"]
