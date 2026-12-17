FROM maven:3.9.11-eclipse-temurin-21 AS build
WORKDIR /workspace
COPY pom.xml .
COPY src ./src
RUN mvn -B -DskipTests package

FROM eclipse-temurin:21-jre
WORKDIR /app
RUN useradd --system --uid 10001 --create-home readnext \
    && mkdir -p /app/data \
    && chown readnext:readnext /app/data
COPY --from=build /workspace/target/readnext-backend-1.0.0.jar /app/app.jar
USER 10001
EXPOSE 8086
ENTRYPOINT ["java", "-jar", "/app/app.jar"]
