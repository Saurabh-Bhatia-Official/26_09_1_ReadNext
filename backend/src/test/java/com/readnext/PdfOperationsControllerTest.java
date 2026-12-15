package com.readnext;

import com.fasterxml.jackson.databind.ObjectMapper;
import org.apache.pdfbox.Loader;
import org.apache.pdfbox.pdmodel.PDDocument;
import org.apache.pdfbox.pdmodel.PDPage;
import org.apache.pdfbox.pdmodel.PDPageContentStream;
import org.apache.pdfbox.pdmodel.font.PDType1Font;
import org.apache.pdfbox.pdmodel.font.Standard14Fonts;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.autoconfigure.web.servlet.AutoConfigureMockMvc;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.http.MediaType;
import org.springframework.mock.web.MockMultipartFile;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.MvcResult;

import java.io.ByteArrayOutputStream;

import static org.assertj.core.api.Assertions.assertThat;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.multipart;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

@SpringBootTest
@AutoConfigureMockMvc
class PdfOperationsControllerTest {

    @Autowired
    private MockMvc mockMvc;

    @Autowired
    private ObjectMapper objectMapper;

    private byte[] createSamplePdf(String lineText) throws Exception {
        try (PDDocument doc = new PDDocument(); ByteArrayOutputStream out = new ByteArrayOutputStream()) {
            PDPage page = new PDPage();
            doc.addPage(page);
            try (PDPageContentStream cs = new PDPageContentStream(doc, page)) {
                cs.beginText();
                cs.setFont(new PDType1Font(Standard14Fonts.FontName.HELVETICA), 14);
                cs.newLineAtOffset(72, 700);
                cs.showText(lineText);
                cs.endText();
            }
            doc.save(out);
            return out.toByteArray();
        }
    }

    @Test
    void mergeRotateWatermarkProtectAndProOperationsProduceValidOutputs() throws Exception {
        MvcResult regRes = mockMvc.perform(post("/api/auth/register")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {"username":"pdf_tester","password":"password123","confirmPassword":"password123"}
                                """))
                .andExpect(status().isCreated())
                .andReturn();
        String token = objectMapper.readTree(regRes.getResponse().getContentAsString())
                .path("data").path("accessToken").asText();

        byte[] pdfA = createSamplePdf("ReadNext Document Alpha");
        byte[] pdfB = createSamplePdf("ReadNext Document Beta");

        MockMultipartFile fileA = new MockMultipartFile("files", "a.pdf", "application/pdf", pdfA);
        MockMultipartFile fileB = new MockMultipartFile("files", "b.pdf", "application/pdf", pdfB);

        // Merge
        byte[] merged = mockMvc.perform(multipart("/api/v1/pdf/merge")
                        .file(fileA).file(fileB)
                        .header("Authorization", "Bearer " + token))
                .andExpect(status().isOk())
                .andReturn().getResponse().getContentAsByteArray();
        try (PDDocument doc = Loader.loadPDF(merged)) {
            assertThat(doc.getNumberOfPages()).isEqualTo(2);
        }

        // Protect and unlock
        byte[] protectedBytes = mockMvc.perform(multipart("/api/v1/pdf/protect")
                        .file(new MockMultipartFile("file", "a.pdf", "application/pdf", pdfA))
                        .param("userPassword", "open123")
                        .param("ownerPassword", "owner123")
                        .header("Authorization", "Bearer " + token))
                .andExpect(status().isOk())
                .andReturn().getResponse().getContentAsByteArray();
        try (PDDocument enc = Loader.loadPDF(protectedBytes, "open123")) {
            assertThat(enc.isEncrypted()).isTrue();
        }

        byte[] unlockedBytes = mockMvc.perform(multipart("/api/v1/pdf/unlock")
                        .file(new MockMultipartFile("file", "protected.pdf", "application/pdf", protectedBytes))
                        .param("password", "open123")
                        .header("Authorization", "Bearer " + token))
                .andExpect(status().isOk())
                .andReturn().getResponse().getContentAsByteArray();
        try (PDDocument dec = Loader.loadPDF(unlockedBytes)) {
            assertThat(dec.isEncrypted()).isFalse();
            assertThat(dec.getNumberOfPages()).isEqualTo(1);
        }

        // Rotate, Watermark, Header/Footer
        byte[] rotated = mockMvc.perform(multipart("/api/v1/pdf/rotate")
                        .file(new MockMultipartFile("file", "a.pdf", "application/pdf", pdfA))
                        .param("degrees", "90")
                        .param("pages", "1")
                        .header("Authorization", "Bearer " + token))
                .andExpect(status().isOk())
                .andReturn().getResponse().getContentAsByteArray();
        try (PDDocument rotDoc = Loader.loadPDF(rotated)) {
            assertThat(rotDoc.getPage(0).getRotation()).isEqualTo(90);
        }

        mockMvc.perform(multipart("/api/v1/pdf/watermark")
                        .file(new MockMultipartFile("file", "a.pdf", "application/pdf", pdfA))
                        .param("text", "CONFIDENTIAL")
                        .header("Authorization", "Bearer " + token))
                .andExpect(status().isOk());

        mockMvc.perform(multipart("/api/v1/pdf/header-footer")
                        .file(new MockMultipartFile("file", "a.pdf", "application/pdf", pdfA))
                        .param("headerText", "ReadNext Header")
                        .param("includePageNumbers", "true")
                        .header("Authorization", "Bearer " + token))
                .andExpect(status().isOk());

        // Upgrade to Pro for compare/convert/sign
        mockMvc.perform(post("/api/v1/subscription/upgrade")
                        .header("Authorization", "Bearer " + token)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {"testPaymentMethod":"TEST_VISA","simulateFailure":false}
                                """))
                .andExpect(status().isOk());

        // Compare
        mockMvc.perform(multipart("/api/v1/pdf/pro/compare")
                        .file(new MockMultipartFile("left", "a.pdf", "application/pdf", pdfA))
                        .file(new MockMultipartFile("right", "b.pdf", "application/pdf", pdfB))
                        .header("Authorization", "Bearer " + token))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data.pagesWithDifferences").value(1));

        // Convert to DOCX (OOXML ZIP starts with PK)
        byte[] docx = mockMvc.perform(multipart("/api/v1/pdf/pro/convert")
                        .file(new MockMultipartFile("file", "a.pdf", "application/pdf", pdfA))
                        .param("format", "docx")
                        .header("Authorization", "Bearer " + token))
                .andExpect(status().isOk())
                .andReturn().getResponse().getContentAsByteArray();
        assertThat(docx.length).isGreaterThan(100);
        assertThat(docx[0]).isEqualTo((byte) 'P');
        assertThat(docx[1]).isEqualTo((byte) 'K');
    }
}
