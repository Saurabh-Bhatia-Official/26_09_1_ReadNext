package com.readnext;

import com.fasterxml.jackson.databind.ObjectMapper;
import com.readnext.entity.DocumentEntity;
import com.readnext.repository.DocumentRepository;
import org.apache.pdfbox.pdmodel.PDDocument;
import org.apache.pdfbox.pdmodel.PDPage;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.autoconfigure.web.servlet.AutoConfigureMockMvc;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.http.MediaType;
import org.springframework.mock.web.MockMultipartFile;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.MvcResult;

import java.io.ByteArrayOutputStream;
import java.time.Instant;
import java.time.temporal.ChronoUnit;

import static org.assertj.core.api.Assertions.assertThat;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.*;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.*;

@SpringBootTest
@AutoConfigureMockMvc
class SyncAndLibraryFlowTest {

    @Autowired
    private MockMvc mockMvc;

    @Autowired
    private ObjectMapper objectMapper;

    @Autowired
    private DocumentRepository documentRepository;

    @Test
    void pushPullAndConflictDetectionWorkEndToEnd() throws Exception {
        MvcResult regRes = mockMvc.perform(post("/api/auth/register")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {"username":"sync_user","password":"password123","confirmPassword":"password123"}
                                """))
                .andExpect(status().isCreated())
                .andReturn();
        String token = objectMapper.readTree(regRes.getResponse().getContentAsString())
                .path("data").path("accessToken").asText();

        long now = System.currentTimeMillis();
        mockMvc.perform(post("/api/sync/push")
                        .header("Authorization", "Bearer " + token)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {
                                  "changes": [
                                    {
                                      "id": "folder-1",
                                      "entityType": "folder",
                                      "operation": "UPSERT",
                                      "baseVersion": 0,
                                      "clientUpdatedAt": %d,
                                      "payload": { "id": "folder-1", "name": "Contracts", "color": 4280391411 }
                                    },
                                    {
                                      "id": "doc-1",
                                      "entityType": "document",
                                      "operation": "UPSERT",
                                      "baseVersion": 0,
                                      "clientUpdatedAt": %d,
                                      "payload": {
                                        "id": "doc-1",
                                        "folderId": "folder-1",
                                        "title": "NDA Draft",
                                        "fileName": "nda.pdf",
                                        "fileSize": 1024,
                                        "pageCount": 3,
                                        "favorite": true
                                      }
                                    }
                                  ]
                                }
                                """.formatted(now, now)))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data.appliedCount").value(2))
                .andExpect(jsonPath("$.data.conflictCount").value(0));

        // Update folder on server to bump version to 2
        mockMvc.perform(post("/api/v1/folders")
                        .header("Authorization", "Bearer " + token)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {"id":"folder-1","name":"Contracts Updated","color":4280391411}
                                """))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data.version").value(2));

        // Stale client push with baseVersion=1 triggers conflict detection
        mockMvc.perform(post("/api/sync/push")
                        .header("Authorization", "Bearer " + token)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {
                                  "changes": [
                                    {
                                      "id": "folder-1",
                                      "entityType": "folder",
                                      "operation": "UPSERT",
                                      "baseVersion": 1,
                                      "clientUpdatedAt": %d,
                                      "payload": { "id": "folder-1", "name": "Stale Name" }
                                    }
                                  ]
                                }
                                """.formatted(now - 5000)))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data.conflictCount").value(1));

        // Pull returns all records
        mockMvc.perform(get("/api/sync/pull?since=0")
                        .header("Authorization", "Bearer " + token))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data.folders[0].name").value("Contracts Updated"))
                .andExpect(jsonPath("$.data.documents[0].title").value("NDA Draft"));

        // Out-of-order batch push (annotation + bookmark + document referencing tag before tag) succeeds cleanly
        mockMvc.perform(post("/api/sync/push")
                        .header("Authorization", "Bearer " + token)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {
                                  "changes": [
                                    {
                                      "id": "ann-1",
                                      "entityType": "annotation",
                                      "operation": "UPSERT",
                                      "baseVersion": 0,
                                      "clientUpdatedAt": %d,
                                      "payload": { "id": "ann-1", "documentId": "doc-2", "pageNumber": 0, "type": "note", "color": 4294961979, "content": "Note" }
                                    },
                                    {
                                      "id": "bm-1",
                                      "entityType": "bookmark",
                                      "operation": "UPSERT",
                                      "baseVersion": 0,
                                      "clientUpdatedAt": %d,
                                      "payload": { "id": "bm-1", "documentId": "doc-2", "pageNumber": 1, "title": "Cover" }
                                    },
                                    {
                                      "id": "doc-2",
                                      "entityType": "document",
                                      "operation": "UPSERT",
                                      "baseVersion": 0,
                                      "clientUpdatedAt": %d,
                                      "payload": {
                                        "id": "doc-2",
                                        "title": "Tagged Doc",
                                        "fileName": "tagged.pdf",
                                        "fileSize": 512,
                                        "pageCount": 2,
                                        "tagIds": ["tag-1"]
                                      }
                                    },
                                    {
                                      "id": "tag-1",
                                      "entityType": "tag",
                                      "operation": "UPSERT",
                                      "baseVersion": 0,
                                      "clientUpdatedAt": %d,
                                      "payload": { "id": "tag-1", "name": "Legal", "category": "Work", "color": 4280391411 }
                                    }
                                  ]
                                }
                                """.formatted(now, now, now, now)))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data.appliedCount").value(4))
                .andExpect(jsonPath("$.data.conflictCount").value(0));
    }

    @Test
    void documentFileSyncDuplicateClearHistoryNotesGoalsAndTrashPurgeWork() throws Exception {
        MvcResult regRes = mockMvc.perform(post("/api/auth/register")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {"username":"full_flow_user","password":"password123","confirmPassword":"password123"}
                                """))
                .andExpect(status().isCreated())
                .andReturn();
        String token = objectMapper.readTree(regRes.getResponse().getContentAsString())
                .path("data").path("accessToken").asText();
        String userId = objectMapper.readTree(regRes.getResponse().getContentAsString())
                .path("data").path("user").path("id").asText();

        long now = System.currentTimeMillis();
        MvcResult docRes = mockMvc.perform(post("/api/v1/documents")
                        .header("Authorization", "Bearer " + token)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {"title":"Research Paper","fileName":"paper.pdf","fileSize":100,"pageCount":1,"lastPage":1,"lastOpenedAt":%d,"pinned":true}
                                """.formatted(now)))
                .andExpect(status().isOk())
                .andReturn();
        String docId = objectMapper.readTree(docRes.getResponse().getContentAsString())
                .path("data").path("id").asText();

        byte[] pdfBytes;
        try (PDDocument pdf = new PDDocument(); ByteArrayOutputStream out = new ByteArrayOutputStream()) {
            pdf.addPage(new PDPage());
            pdf.addPage(new PDPage());
            pdf.save(out);
            pdfBytes = out.toByteArray();
        }
        MockMultipartFile filePart = new MockMultipartFile("file", "paper.pdf", "application/pdf", pdfBytes);
        mockMvc.perform(multipart("/api/v1/documents/" + docId + "/file")
                        .file(filePart)
                        .header("Authorization", "Bearer " + token))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data.documentId").value(docId));

        MvcResult dlRes = mockMvc.perform(get("/api/v1/documents/" + docId + "/file")
                        .header("Authorization", "Bearer " + token))
                .andExpect(status().isOk())
                .andExpect(content().contentType(MediaType.APPLICATION_PDF))
                .andReturn();
        assertThat(dlRes.getResponse().getContentAsByteArray()).isEqualTo(pdfBytes);

        MvcResult dupRes = mockMvc.perform(post("/api/v1/documents/" + docId + "/duplicate")
                        .header("Authorization", "Bearer " + token))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data.title").value("Research Paper (Copy)"))
                .andReturn();
        String copyId = objectMapper.readTree(dupRes.getResponse().getContentAsString())
                .path("data").path("id").asText();

        mockMvc.perform(get("/api/v1/documents/" + copyId + "/file")
                        .header("Authorization", "Bearer " + token))
                .andExpect(status().isOk());

        MvcResult noteRes = mockMvc.perform(post("/api/v1/notes")
                        .header("Authorization", "Bearer " + token)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {"documentId":"%s","pageNumber":2,"title":"Key Finding","content":"Important paragraph summary"}
                                """.formatted(docId)))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data.title").value("Key Finding"))
                .andReturn();
        String noteId = objectMapper.readTree(noteRes.getResponse().getContentAsString())
                .path("data").path("id").asText();

        mockMvc.perform(get("/api/v1/documents/" + docId + "/notes")
                        .header("Authorization", "Bearer " + token))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data[0].id").value(noteId));

        mockMvc.perform(put("/api/v1/reading/goals")
                        .header("Authorization", "Bearer " + token)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {"dailyPagesTarget":30,"dailyMinutesTarget":45,"weeklyDocsTarget":4,"reminderEnabled":true,"reminderHour":19,"reminderMinute":30}
                                """))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data.dailyPagesTarget").value(30))
                .andExpect(jsonPath("$.data.reminderEnabled").value(true));

        mockMvc.perform(post("/api/v1/reading/activity")
                        .header("Authorization", "Bearer " + token)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {"documentId":"%s","activityDate":"2026-12-21","pagesRead":15,"secondsSpent":900}
                                """.formatted(docId)))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data.pagesRead").value(15));

        mockMvc.perform(get("/api/sync/pull?since=0")
                        .header("Authorization", "Bearer " + token))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data.notes[0].title").value("Key Finding"))
                .andExpect(jsonPath("$.data.readingGoal.dailyPagesTarget").value(30))
                .andExpect(jsonPath("$.data.readingSessions[0].pagesRead").value(15))
                .andExpect(jsonPath("$.data.availableFileDocumentIds").isArray());

        mockMvc.perform(delete("/api/v1/recent")
                        .header("Authorization", "Bearer " + token))
                .andExpect(status().isOk());
        mockMvc.perform(get("/api/v1/recent")
                        .header("Authorization", "Bearer " + token))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data").isEmpty());

        DocumentEntity copyEntity = documentRepository.findByIdAndUserId(copyId, userId).orElseThrow();
        copyEntity.setDeletedAt(Instant.now().minus(31, ChronoUnit.DAYS).toEpochMilli());
        documentRepository.save(copyEntity);

        mockMvc.perform(post("/api/v1/trash/purge-expired")
                        .header("Authorization", "Bearer " + token))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data.purgedCount").value(1));
        assertThat(documentRepository.findByIdAndUserId(copyId, userId)).isEmpty();
    }
}
