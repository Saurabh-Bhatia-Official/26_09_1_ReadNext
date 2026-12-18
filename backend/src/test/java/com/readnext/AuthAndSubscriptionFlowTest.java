package com.readnext;

import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.autoconfigure.web.servlet.AutoConfigureMockMvc;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.http.MediaType;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.MvcResult;

import static org.assertj.core.api.Assertions.assertThat;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.*;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.*;

@SpringBootTest
@AutoConfigureMockMvc
class AuthAndSubscriptionFlowTest {

    @Autowired
    private MockMvc mockMvc;

    @Autowired
    private ObjectMapper objectMapper;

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

        MvcResult backupRes = mockMvc.perform(multipart("/api/v1/pro/cloud-backups/" + docId)
                        .file(new org.springframework.mock.web.MockMultipartFile("file", "report.pdf", "application/pdf", "%PDF-1.4\n%%EOF".getBytes()))
                        .header("Authorization", "Bearer " + token))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data.documentId").value(docId))
                .andReturn();
        String backupId = objectMapper.readTree(backupRes.getResponse().getContentAsString())
                .path("data").path("id").asText();
        mockMvc.perform(get("/api/v1/pro/cloud-backups/" + backupId + "/download")
                        .header("Authorization", "Bearer " + token))
                .andExpect(status().isOk());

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
}
