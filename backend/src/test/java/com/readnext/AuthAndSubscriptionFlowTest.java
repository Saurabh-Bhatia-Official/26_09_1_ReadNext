package com.readnext;

import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import com.readnext.config.ReadNextProperties;
import com.readnext.entity.AppUser;
import com.readnext.repository.AppUserRepository;
import com.readnext.security.JwtService;
import org.apache.pdfbox.pdmodel.PDDocument;
import org.apache.pdfbox.pdmodel.PDPage;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.autoconfigure.web.servlet.AutoConfigureMockMvc;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.http.MediaType;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.MvcResult;

import java.io.ByteArrayOutputStream;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.*;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.*;

@SpringBootTest
@AutoConfigureMockMvc
class AuthAndSubscriptionFlowTest {

    @Autowired
    private MockMvc mockMvc;

    @Autowired
    private ObjectMapper objectMapper;

    @Autowired
    private AppUserRepository userRepository;

    private byte[] createSamplePdf() throws Exception {
        try (PDDocument document = new PDDocument(); ByteArrayOutputStream output = new ByteArrayOutputStream()) {
            document.addPage(new PDPage());
            document.save(output);
            return output.toByteArray();
        }
    }

    @Test
    void jwtServiceRejectsSecretsShorterThanTheHmacMinimum() {
        var properties = new ReadNextProperties(
                new ReadNextProperties.SecurityProperties("short-secret", 3600),
                new ReadNextProperties.CorsProperties(java.util.List.of())
        );

        assertThatThrownBy(() -> new JwtService(properties))
                .isInstanceOf(IllegalArgumentException.class)
                .hasMessageContaining("32 bytes");
    }

    @Test
    void privateAuthEndpointsRequireBearerToken() throws Exception {
        mockMvc.perform(get("/api/auth/me"))
                .andExpect(status().isUnauthorized())
                .andExpect(jsonPath("$.errorCode").value("UNAUTHORIZED"));

        mockMvc.perform(put("/api/v1/auth/profile")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {"displayName":"Unauthenticated"}
                                """))
                .andExpect(status().isUnauthorized());

        mockMvc.perform(post("/api/auth/change-password")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {"currentPassword":"old-password","newPassword":"new-password"}
                                """))
                .andExpect(status().isUnauthorized());

        mockMvc.perform(post("/api/v1/auth/logout"))
                .andExpect(status().isUnauthorized());
    }

    @Test
    void fullAuthDemoSubscriptionAndDataPreservationFlow() throws Exception {
        // 1. Health check
        mockMvc.perform(get("/api/health"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.success").value(true));

        // 2. Demo login works without registration
        mockMvc.perform(post("/api/auth/demo"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data.accessToken").isNotEmpty())
                .andExpect(jsonPath("$.data.user.demo").value(true));

        // 3. Password mismatch validation
        mockMvc.perform(post("/api/auth/register")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {"username":"alice_test","password":"secret123","confirmPassword":"wrong"}
                                """))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.errorCode").value("PASSWORD_MISMATCH"));

        // 4. Register valid user
        MvcResult regRes = mockMvc.perform(post("/api/auth/register")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {"username":"alice_test","password":"secret123","confirmPassword":"secret123"}
                                """))
                .andExpect(status().isCreated())
                .andExpect(jsonPath("$.data.user.plan").value("FREE"))
                .andReturn();

        String token = objectMapper.readTree(regRes.getResponse().getContentAsString())
                .path("data").path("accessToken").asText();
        String userId = objectMapper.readTree(regRes.getResponse().getContentAsString())
                .path("data").path("user").path("id").asText();

        // 5. Duplicate username rejected
        mockMvc.perform(post("/api/auth/register")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {"username":"alice_test","password":"secret123","confirmPassword":"secret123"}
                                """))
                .andExpect(status().isConflict())
                .andExpect(jsonPath("$.errorCode").value("USERNAME_EXISTS"));

        // 5b. Login, profile update, and change-password
        mockMvc.perform(post("/api/auth/login")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {"username":"alice_test","password":"secret123"}
                                """))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data.accessToken").isNotEmpty());

        mockMvc.perform(put("/api/auth/profile")
                        .header("Authorization", "Bearer " + token)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {"displayName":"Alice Updated"}
                                """))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data.displayName").value("Alice Updated"));

        mockMvc.perform(post("/api/auth/change-password")
                        .header("Authorization", "Bearer " + token)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {"currentPassword":"secret123","newPassword":"newsecret123"}
                                """))
                .andExpect(status().isOk());

        mockMvc.perform(post("/api/auth/login")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {"username":"alice_test","password":"newsecret123"}
                                """))
                .andExpect(status().isOk());

        // 6. Save a document on Free plan
        MvcResult docRes = mockMvc.perform(post("/api/v1/documents")
                        .header("Authorization", "Bearer " + token)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {"title":"Annual Report","fileName":"report.pdf","fileSize":2048,"pageCount":5,"favorite":true}
                                """))
                .andExpect(status().isOk())
                .andReturn();
        String docId = objectMapper.readTree(docRes.getResponse().getContentAsString())
                .path("data").path("id").asText();
        assertThat(docId).isNotBlank();

        // 7. Pro endpoint blocked on Free plan
        mockMvc.perform(get("/api/v1/pro/analytics")
                        .header("Authorization", "Bearer " + token))
                .andExpect(status().isPaymentRequired());
        mockMvc.perform(get("/api/v1/pro/workspaces")
                        .header("Authorization", "Bearer " + token))
                .andExpect(status().isPaymentRequired());

        // 8. Simulated test payment failure keeps Free plan
        mockMvc.perform(post("/api/v1/subscription/upgrade")
                        .header("Authorization", "Bearer " + token)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {"testPaymentMethod":"CARD_DECLINE","simulateFailure":true}
                                """))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.errorCode").value("PAYMENT_FAILED"));

        // 9. Successful test payment upgrades to Pro
        mockMvc.perform(post("/api/v1/subscription/upgrade")
                        .header("Authorization", "Bearer " + token)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {"testPaymentMethod":"TEST_VISA_4242","simulateFailure":false,"durationDays":30}
                                """))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data.plan").value("PRO"));

        // 10. Pro endpoint now accessible (analytics + cloud backup upload/download)
        mockMvc.perform(get("/api/v1/pro/analytics")
                        .header("Authorization", "Bearer " + token))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data.totalDocuments").value(1));

        MvcResult workspaceRes = mockMvc.perform(post("/api/v1/pro/workspaces")
                        .header("Authorization", "Bearer " + token)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {"name":"ReadNext Team","description":"Shared workspace"}
                                """))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data.name").value("ReadNext Team"))
                .andReturn();
        String workspaceId = objectMapper.readTree(workspaceRes.getResponse().getContentAsString())
                .path("data").path("id").asText();

        mockMvc.perform(get("/api/v1/pro/workspaces")
                        .header("Authorization", "Bearer " + token))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data[0].id").value(workspaceId));

        MvcResult bobRegistration = mockMvc.perform(post("/api/auth/register")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {"username":"bob_test","password":"secret123","confirmPassword":"secret123"}
                                """))
                .andExpect(status().isCreated())
                .andReturn();
        String bobToken = objectMapper.readTree(bobRegistration.getResponse().getContentAsString())
                .path("data").path("accessToken").asText();

        mockMvc.perform(multipart("/api/v1/pro/cloud-backups/" + docId)
                        .file(new org.springframework.mock.web.MockMultipartFile(
                                "file", "not-a-pdf.pdf", "application/pdf", "not a PDF".getBytes(java.nio.charset.StandardCharsets.UTF_8)))
                        .header("Authorization", "Bearer " + token))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.errorCode").value("INVALID_PDF"));

        byte[] sharedPdf = createSamplePdf();
        MvcResult backupRes = mockMvc.perform(multipart("/api/v1/pro/cloud-backups/" + docId)
                        .file(new org.springframework.mock.web.MockMultipartFile(
                                "file", "report.pdf", "application/pdf", sharedPdf))
                        .header("Authorization", "Bearer " + token))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data.documentId").value(docId))
                .andReturn();
        String backupId = objectMapper.readTree(backupRes.getResponse().getContentAsString())
                .path("data").path("id").asText();

        mockMvc.perform(post("/api/v1/pro/collaborations")
                        .header("Authorization", "Bearer " + token)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {"sharedWithUsername":"bob_test","permission":"VIEW"}
                                """))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.errorCode").value("SHARE_TARGET_REQUIRED"));

        mockMvc.perform(post("/api/v1/pro/collaborations")
                        .header("Authorization", "Bearer " + token)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {"workspaceId":"%s","sharedWithUsername":"bob_test","permission":"VIEW"}
                                """.formatted(workspaceId)))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.errorCode").value("WORKSPACE_SHARING_UNAVAILABLE"));

        mockMvc.perform(post("/api/v1/pro/collaborations")
                        .header("Authorization", "Bearer " + token)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {"documentId":"%s","sharedWithUsername":"bob_test","permission":"EDIT"}
                                """.formatted(docId)))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.errorCode").value("VALIDATION_ERROR"));

        MvcResult shareRes = mockMvc.perform(post("/api/v1/pro/collaborations")
                        .header("Authorization", "Bearer " + token)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {"documentId":"%s","sharedWithUsername":"bob_test","permission":"VIEW"}
                                """.formatted(docId)))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data.sharedWithUsername").value("bob_test"))
                .andReturn();
        String collaborationId = objectMapper.readTree(shareRes.getResponse().getContentAsString())
                .path("data").path("id").asText();

        mockMvc.perform(get("/api/v1/pro/collaborations")
                        .header("Authorization", "Bearer " + token))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data[0].id").value(collaborationId));

        mockMvc.perform(get("/api/v1/pro/collaborations")
                        .header("Authorization", "Bearer " + bobToken))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data[0].id").value(collaborationId));
        mockMvc.perform(get("/api/v1/pro/collaborations/" + collaborationId + "/download")
                        .header("Authorization", "Bearer " + bobToken))
                .andExpect(status().isOk())
                .andExpect(content().contentType(MediaType.APPLICATION_PDF))
                .andExpect(content().bytes(sharedPdf));
        mockMvc.perform(get("/api/v1/pro/collaborations/" + collaborationId + "/download")
                        .header("Authorization", "Bearer " + token))
                .andExpect(status().isNotFound());

        mockMvc.perform(get("/api/v1/pro/enterprise/users")
                        .header("Authorization", "Bearer " + token))
                .andExpect(status().isForbidden())
                .andExpect(jsonPath("$.errorCode").value("ADMIN_REQUIRED"));

        mockMvc.perform(put("/api/v1/pro/enterprise/users/" + userId)
                        .header("Authorization", "Bearer " + token)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {"role":"ADMIN","plan":"PRO"}
                                """))
                .andExpect(status().isForbidden())
                .andExpect(jsonPath("$.errorCode").value("ADMIN_REQUIRED"));

        mockMvc.perform(get("/api/v1/pro/enterprise/audit-logs")
                        .header("Authorization", "Bearer " + token))
                .andExpect(status().isForbidden())
                .andExpect(jsonPath("$.errorCode").value("ADMIN_REQUIRED"));

        mockMvc.perform(get("/api/v1/pro/cloud-backups/" + backupId + "/download")
                        .header("Authorization", "Bearer " + token))
                .andExpect(status().isOk());
        mockMvc.perform(delete("/api/v1/pro/cloud-backups/" + backupId)
                        .header("Authorization", "Bearer " + token))
                .andExpect(status().isConflict())
                .andExpect(jsonPath("$.errorCode").value("BACKUP_HAS_ACTIVE_SHARES"));
        mockMvc.perform(get("/api/v1/pro/collaborations/" + collaborationId + "/download")
                        .header("Authorization", "Bearer " + bobToken))
                .andExpect(status().isOk())
                .andExpect(content().bytes(sharedPdf));
        mockMvc.perform(delete("/api/v1/pro/collaborations/" + collaborationId)
                        .header("Authorization", "Bearer " + token))
                .andExpect(status().isOk());
        mockMvc.perform(get("/api/v1/pro/cloud-backups/" + backupId + "/download")
                        .header("Authorization", "Bearer " + token))
                .andExpect(status().isOk())
                .andExpect(content().bytes(sharedPdf));
        mockMvc.perform(delete("/api/v1/pro/cloud-backups/" + backupId)
                        .header("Authorization", "Bearer " + token))
                .andExpect(status().isOk());
        mockMvc.perform(get("/api/v1/pro/cloud-backups/" + backupId + "/download")
                        .header("Authorization", "Bearer " + token))
                .andExpect(status().isNotFound());
        mockMvc.perform(get("/api/v1/pro/collaborations/" + collaborationId + "/download")
                        .header("Authorization", "Bearer " + bobToken))
                .andExpect(status().isNotFound());
        mockMvc.perform(get("/api/v1/documents")
                        .header("Authorization", "Bearer " + token))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data.items[0].cloudBackedUp").value(false));
        mockMvc.perform(multipart("/api/v1/pro/cloud-backups/" + docId)
                        .file(new org.springframework.mock.web.MockMultipartFile(
                                "file", "report.pdf", "application/pdf", sharedPdf))
                        .header("Authorization", "Bearer " + token))
                .andExpect(status().isOk());
        MvcResult renewedShare = mockMvc.perform(post("/api/v1/pro/collaborations")
                        .header("Authorization", "Bearer " + token)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {"documentId":"%s","sharedWithUsername":"bob_test","permission":"VIEW"}
                                """.formatted(docId)))
                .andExpect(status().isOk())
                .andReturn();
        String renewedCollaborationId = objectMapper.readTree(renewedShare.getResponse().getContentAsString())
                .path("data").path("id").asText();
        mockMvc.perform(get("/api/v1/pro/collaborations/" + renewedCollaborationId + "/download")
                        .header("Authorization", "Bearer " + bobToken))
                .andExpect(status().isOk())
                .andExpect(content().bytes(sharedPdf));

        // 11. Downgrade to Free preserves user's documents
        mockMvc.perform(post("/api/v1/subscription/downgrade")
                        .header("Authorization", "Bearer " + token)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {"reason":"Testing downgrade"}
                                """))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data.plan").value("FREE"));

        // Pro gated again
        mockMvc.perform(get("/api/v1/pro/analytics")
                        .header("Authorization", "Bearer " + token))
                .andExpect(status().isPaymentRequired());
        mockMvc.perform(delete("/api/v1/pro/collaborations/" + collaborationId)
                        .header("Authorization", "Bearer " + token))
                .andExpect(status().isOk());
        mockMvc.perform(delete("/api/v1/pro/collaborations/" + renewedCollaborationId)
                        .header("Authorization", "Bearer " + token))
                .andExpect(status().isOk());
        mockMvc.perform(get("/api/v1/pro/collaborations/" + renewedCollaborationId + "/download")
                        .header("Authorization", "Bearer " + bobToken))
                .andExpect(status().isNotFound());

        // Existing documents remain intact!
        MvcResult listRes = mockMvc.perform(get("/api/v1/documents")
                        .header("Authorization", "Bearer " + token))
                .andExpect(status().isOk())
                .andReturn();
        JsonNode items = objectMapper.readTree(listRes.getResponse().getContentAsString())
                .path("data").path("items");
        assertThat(items.size()).isEqualTo(1);
        assertThat(items.get(0).path("id").asText()).isEqualTo(docId);
    }

    @Test
    void enterpriseAdminCanManageUsersAndPlanStateWithoutSelfLockout() throws Exception {
        MvcResult adminRegistration = mockMvc.perform(post("/api/auth/register")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {"username":"enterprise_admin_test","password":"secret123","confirmPassword":"secret123"}
                                """))
                .andExpect(status().isCreated())
                .andReturn();
        String adminId = objectMapper.readTree(adminRegistration.getResponse().getContentAsString())
                .path("data").path("user").path("id").asText();
        AppUser admin = userRepository.findByIdAndDeletedAtIsNull(adminId).orElseThrow();
        admin.setRole("ENTERPRISE_ADMIN");
        userRepository.save(admin);

        MvcResult adminLogin = mockMvc.perform(post("/api/auth/login")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {"username":"enterprise_admin_test","password":"secret123"}
                                """))
                .andExpect(status().isOk())
                .andReturn();
        String adminToken = objectMapper.readTree(adminLogin.getResponse().getContentAsString())
                .path("data").path("accessToken").asText();

        mockMvc.perform(post("/api/v1/subscription/upgrade")
                        .header("Authorization", "Bearer " + adminToken)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {"testPaymentMethod":"TEST_VISA_4242","simulateFailure":false,"durationDays":30}
                                """))
                .andExpect(status().isOk());

        MvcResult memberRegistration = mockMvc.perform(post("/api/auth/register")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {"username":"enterprise_member_test","password":"secret123","confirmPassword":"secret123"}
                                """))
                .andExpect(status().isCreated())
                .andReturn();
        JsonNode memberData = objectMapper.readTree(memberRegistration.getResponse().getContentAsString()).path("data");
        String memberId = memberData.path("user").path("id").asText();
        String memberToken = memberData.path("accessToken").asText();

        mockMvc.perform(get("/api/v1/pro/enterprise/users")
                        .header("Authorization", "Bearer " + adminToken))
                .andExpect(status().isOk());

        mockMvc.perform(put("/api/v1/pro/enterprise/users/" + memberId)
                        .header("Authorization", "Bearer " + adminToken)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {"role":"USER","plan":"PRO"}
                                """))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data.plan").value("PRO"));

        mockMvc.perform(get("/api/v1/subscription")
                        .header("Authorization", "Bearer " + memberToken))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data.plan").value("PRO"));

        mockMvc.perform(get("/api/v1/pro/enterprise/audit-logs")
                        .header("Authorization", "Bearer " + adminToken))
                .andExpect(status().isOk());

        mockMvc.perform(put("/api/v1/pro/enterprise/users/" + adminId)
                        .header("Authorization", "Bearer " + adminToken)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {"role":"ENTERPRISE_ADMIN","plan":"FREE"}
                                """))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.errorCode").value("CANNOT_CHANGE_OWN_PLAN"));
    }
}
