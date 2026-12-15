package com.readnext;

import com.fasterxml.jackson.databind.ObjectMapper;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.autoconfigure.web.servlet.AutoConfigureMockMvc;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.http.MediaType;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.MvcResult;

import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

@SpringBootTest
@AutoConfigureMockMvc
class SyncAndLibraryFlowTest {

    @Autowired
    private MockMvc mockMvc;

    @Autowired
    private ObjectMapper objectMapper;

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
}
