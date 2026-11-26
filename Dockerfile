# Calculadora de Tributos – Simples Nacional (github.com/ReceitaFederal/calculadora-rtc-simples-nacional), perfil offline.
# Copiar para a raiz do fork como "Dockerfile". O repositório não traz a pasta flyway/: ela vem do regime regular, na MESMA
# versão travada (o workflow faz o checkout dela em ./flyway antes do build, como manda o README do upstream).
#
# Upstream 1.0.2: Java 25 e Spring Boot 4.1; API em :8082/api e actuator em :9103/health.

# Maven da imagem oficial em vez do mvnw: o wrapper baixa o próprio jar (que não está no git) e quebra com CRLF.
FROM maven:3.9-eclipse-temurin-25 AS build
WORKDIR /src

COPY pom.xml ./
RUN mvn -B -q dependency:go-offline

COPY flyway flyway
RUN mkdir -p calculadora/db && mvn -B flyway:migrate -Dflyway.configFiles=./flyway/flyway-pro.conf --errors

COPY src src
RUN mvn -B -DskipTests package

FROM eclipse-temurin:25-jre-alpine

RUN apk add --no-cache tzdata \
    && addgroup -S rtc && adduser -S -G rtc rtc

ENV TZ=America/Sao_Paulo \
    SPRING_PROFILES_ACTIVE=offline \
    SERVER_PORT=8082 \
    JAVA_TOOL_OPTIONS="-XX:MaxRAMPercentage=75 -XX:+ExitOnOutOfMemoryError"

WORKDIR /app

COPY --from=build /src/target/api-simples-nacional.jar app.jar
COPY --from=build /src/calculadora/db/calculadora-pro.db calculadora/db/calculadora-pro.db

USER rtc

EXPOSE 8082

HEALTHCHECK --interval=30s --timeout=5s --start-period=90s --retries=3 \
    CMD wget -qO- http://127.0.0.1:9103/health || exit 1

ENTRYPOINT ["java", "-jar", "/app/app.jar"]
