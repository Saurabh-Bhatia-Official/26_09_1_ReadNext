package com.readnext;

import org.springframework.boot.SpringApplication;
import org.springframework.boot.autoconfigure.SpringBootApplication;
import org.springframework.boot.context.properties.ConfigurationPropertiesScan;

@SpringBootApplication
@ConfigurationPropertiesScan
public class ReadNextApplication {
    public static void main(String[] args) {
        SpringApplication.run(ReadNextApplication.class, args);
    }
}
