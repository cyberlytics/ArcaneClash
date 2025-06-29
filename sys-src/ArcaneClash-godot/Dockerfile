FROM ubuntu:22.04

RUN apt-get update && apt-get install -y \
    libx11-6 libxcursor1 libxrandr2 libxi6 \
    libasound2 libpulse0 libxinerama1 libglib2.0-0 \
    && apt-get clean

RUN useradd -ms /bin/bash arcaneuser

WORKDIR /home/arcaneuser/app
COPY --chown=arcaneuser:arcaneuser ArcaneClashServer.x86_64 .
COPY --chown=arcaneuser:arcaneuser ArcaneClashServer.pck .
RUN chmod +x ArcaneClashServer.x86_64
USER arcaneuser

# Start
CMD ["./ArcaneClashServer.x86_64", "--headless"]
