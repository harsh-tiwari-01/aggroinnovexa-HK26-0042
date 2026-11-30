FROM ghcr.io/cirruslabs/flutter:stable AS build

ARG TEXTNEXA_API_URL=http://localhost:8000
WORKDIR /app

COPY pubspec.yaml analysis_options.yaml ./
RUN flutter pub get

COPY lib ./lib
COPY test ./test
RUN flutter create --platforms=web . && \
    flutter build web --release --dart-define=TEXTNEXA_API_URL=${TEXTNEXA_API_URL}

FROM nginx:alpine
COPY nginx.conf /etc/nginx/conf.d/default.conf
COPY --from=build /app/build/web /usr/share/nginx/html
EXPOSE 80
CMD ["nginx", "-g", "daemon off;"]
