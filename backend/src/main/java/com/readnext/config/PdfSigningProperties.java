package com.readnext.config;

import org.springframework.boot.context.properties.ConfigurationProperties;

@ConfigurationProperties(prefix = "readnext.pdf.signing")
public record PdfSigningProperties(
        String keystorePath,
        String keystorePassword,
        String keyAlias
) {
}
