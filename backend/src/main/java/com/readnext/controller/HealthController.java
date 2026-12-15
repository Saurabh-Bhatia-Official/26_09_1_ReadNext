package com.readnext.controller;

import com.readnext.dto.ApiResponse;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

import java.util.Map;

@RestController
@RequestMapping({"/api/health", "/api/v1/health"})
public class HealthController {

    @GetMapping
    public ApiResponse<Map<String, Object>> health() {
        return ApiResponse.ok("ReadNext API is running", Map.of(
                "service", "readnext-backend",
                "status", "UP"
        ));
    }
}
