package com.readnext.service;

import com.readnext.entity.AuditLogEntity;
import com.readnext.repository.AuditLogRepository;
import org.springframework.stereotype.Service;

import java.time.Instant;
import java.util.UUID;

@Service
public class AuditService {
    private final AuditLogRepository auditLogRepository;

    public AuditService(AuditLogRepository auditLogRepository) {
        this.auditLogRepository = auditLogRepository;
    }

    public void record(String userId, String actorUsername, String action, String targetType, String targetId, String details) {
        AuditLogEntity log = new AuditLogEntity();
        log.setId(UUID.randomUUID().toString());
        log.setUserId(userId);
        log.setActorUsername(actorUsername);
        log.setAction(action);
        log.setTargetType(targetType);
        log.setTargetId(targetId);
        log.setDetails(details);
        log.setCreatedAt(Instant.now().toEpochMilli());
        auditLogRepository.save(log);
    }
}
