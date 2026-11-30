# ---------- 构建阶段：Maven 打包，无需本机预先 mvn package ----------
FROM maven:3.9-eclipse-temurin-17 AS build
WORKDIR /build
COPY maven-settings.xml /root/.m2/settings.xml
COPY pom.xml .
RUN mvn -q -B dependency:go-offline || true
COPY src ./src
RUN mvn -q -B -DskipTests package

# ---------- 运行阶段：JRE + 转换引擎 ----------
FROM eclipse-temurin:17-jre-jammy

# 转换引擎（开源算法）：ffmpeg/ imagemagick / libreoffice / pandoc 及中日韩字体
RUN apt-get update && apt-get install -y --no-install-recommends \
        ffmpeg \
        imagemagick \
        libreoffice \
        pandoc \
        fonts-noto-cjk \
        fonts-dejavu \
    && rm -rf /var/lib/apt/lists/*

WORKDIR /app
COPY --from=build /build/target/campus-format-server.jar app.jar

ENV CAMPUS_STORAGE_LOCAL_PATH=/data/campus-format/files
EXPOSE 8080
ENTRYPOINT ["java", "-jar", "app.jar"]