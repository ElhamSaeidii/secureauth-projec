FROM ghcr.io/cirruslabs/flutter:stable AS build
WORKDIR /app
ARG API_BASE_URL=https://localhost
ENV API_BASE_URL=$API_BASE_URL
COPY pubspec.yaml .
RUN flutter pub get
COPY . .
RUN flutter build web --release --dart-define=API_BASE_URL=$API_BASE_URL

FROM nginx:1.27-bookworm
COPY --from=build /app/build/web /usr/share/nginx/html
COPY nginx.conf /etc/nginx/conf.d/default.conf
EXPOSE 80
