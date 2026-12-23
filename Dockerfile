FROM debian:bookworm-slim
ARG GODOT_VERSION=4.8-stable
RUN apt-get update && apt-get install -y --no-install-recommends ca-certificates curl unzip nginx libx11-6 libxcursor1 libxinerama1 libxi6 libxrandr2 libgl1 libasound2 libfontconfig1 libpulse0 libdbus-1-3 && rm -rf /var/lib/apt/lists/*
RUN curl -fL "https://github.com/godotengine/godot-builds/releases/download/${GODOT_VERSION}/Godot_v${GODOT_VERSION}_linux.x86_64.zip" -o /tmp/godot.zip && unzip /tmp/godot.zip -d /tmp/godot && install -m 755 /tmp/godot/Godot_v${GODOT_VERSION}_linux.x86_64 /usr/local/bin/godot && rm -rf /tmp/godot*
WORKDIR /app
COPY . .
ENV GODOT_SILENCE_ROOT_WARNING=1
RUN godot --headless --path /app --import
ENV PORT=10000
EXPOSE 10000
CMD ["sh", "/app/Server/render-start.sh"]
