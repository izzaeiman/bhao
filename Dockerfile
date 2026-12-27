# The app, built as a website
FROM ghcr.io/cirruslabs/flutter:stable AS web
WORKDIR /src/app
COPY app/pubspec.yaml ./
RUN flutter pub get
COPY app/ ./
RUN flutter build web --release

# The price server, which also serves the website
FROM python:3.13-slim
RUN apt-get update && apt-get install -y --no-install-recommends libgomp1 && rm -rf /var/lib/apt/lists/*
WORKDIR /srv/api
COPY api/requirements.txt ./
RUN pip install --no-cache-dir -r requirements.txt
COPY api/app ./app
COPY api/model ./model
COPY data/islamabad_homes.csv /srv/data/islamabad_homes.csv
COPY --from=web /src/app/build/web /srv/app/build/web
RUN useradd --no-create-home app
USER app
CMD ["sh", "-c", "exec uvicorn app.main:app --host 0.0.0.0 --port ${PORT:-8000}"]
