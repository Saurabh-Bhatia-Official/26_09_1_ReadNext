package com.readnext.config;

import org.springframework.boot.context.properties.ConfigurationProperties;

import java.util.List;

@ConfigurationProperties(prefix = "readnext")
public record ReadNextProperties(
        SecurityProperties security,
        CorsProperties cors
) {
    public record SecurityProperties(
            String jwtSecret,
            long jwtExpirationSeconds
    ) {}

    public record CorsProperties(
            List<String> allowedOrigins
    ) {}
}
