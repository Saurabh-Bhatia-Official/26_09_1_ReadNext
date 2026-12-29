package com.readnext;

import com.fasterxml.jackson.databind.ObjectMapper;
import com.readnext.dto.ProDtos;
import com.readnext.exception.ApiException;
import com.readnext.service.PdfOperationsService;
import org.apache.pdfbox.Loader;
import org.apache.pdfbox.pdmodel.PDDocument;
import org.apache.pdfbox.pdmodel.PDPage;
import org.apache.pdfbox.pdmodel.PDPageContentStream;
import org.apache.pdfbox.pdmodel.common.PDRectangle;
import org.apache.pdfbox.pdmodel.font.PDType1Font;
import org.apache.pdfbox.pdmodel.font.Standard14Fonts;
import org.apache.pdfbox.pdmodel.interactive.form.PDAcroForm;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.autoconfigure.web.servlet.AutoConfigureMockMvc;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.http.MediaType;
import org.springframework.mock.web.MockMultipartFile;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.MvcResult;

import java.io.ByteArrayOutputStream;
import java.io.ByteArrayInputStream;
import java.util.ArrayList;
import java.util.List;
import java.util.zip.ZipInputStream;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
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

    @Autowired
    private PdfOperationsService pdfService;

    private byte[] createEmptyPdf() throws Exception {
        try (PDDocument doc = new PDDocument(); ByteArrayOutputStream out = new ByteArrayOutputStream()) {
            doc.save(out);
            return out.toByteArray();
        }
    }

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

    private byte[] createMultiPagePdf(String... lineTexts) throws Exception {
        try (PDDocument doc = new PDDocument(); ByteArrayOutputStream out = new ByteArrayOutputStream()) {
            for (String lineText : lineTexts) {
                PDPage page = new PDPage();
                doc.addPage(page);
                try (PDPageContentStream cs = new PDPageContentStream(doc, page)) {
                    cs.beginText();
                    cs.setFont(new PDType1Font(Standard14Fonts.FontName.HELVETICA), 14);
                    cs.newLineAtOffset(72, 700);
                    cs.showText(lineText);
                    cs.endText();
                }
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

        byte[] formPdf = mockMvc.perform(multipart("/api/v1/pdf/pro/forms")
                        .file(new MockMultipartFile("file", "form.pdf", "application/pdf", pdfA))
                        .param("fieldsJson", """
                                [{"name":"customer_name","label":"Customer name","required":true,"page":1,"x":36,"y":742,"w":523,"h":24}]
                                """)
                        .param("valuesJson", """
                                {"customer_name":"Ada Lovelace"}
                                """)
                        .header("Authorization", "Bearer " + token))
                .andExpect(status().isOk())
                .andReturn().getResponse().getContentAsByteArray();
        try (PDDocument formDoc = Loader.loadPDF(formPdf)) {
            PDAcroForm acroForm = formDoc.getDocumentCatalog().getAcroForm();
            assertThat(acroForm).isNotNull();
            assertThat(acroForm.getField("customer_name").getValueAsString())
                    .isEqualTo("Ada Lovelace");
            assertThat(acroForm.getField("customer_name").getAlternateFieldName())
                    .isEqualTo("Customer name");
            assertThat(acroForm.getField("customer_name").isRequired()).isTrue();
            assertThat(acroForm.getField("customer_name").getWidgets()).hasSize(1);
        }

        byte[] blankFormPdf = mockMvc.perform(multipart("/api/v1/pdf/pro/forms")
                        .file(new MockMultipartFile("file", "blank-form.pdf", "application/pdf", pdfA))
                        .param("fieldsJson", """
                                [{"name":"delivery_address","label":"Delivery address","required":true,"page":1,"x":36,"y":700,"w":523,"h":24}]
                                """)
                        .header("Authorization", "Bearer " + token))
                .andExpect(status().isOk())
                .andReturn().getResponse().getContentAsByteArray();
        try (PDDocument formDoc = Loader.loadPDF(blankFormPdf)) {
            var field = formDoc.getDocumentCatalog().getAcroForm().getField("delivery_address");
            assertThat(field).isNotNull();
            assertThat(field.getAlternateFieldName()).isEqualTo("Delivery address");
            assertThat(field.isRequired()).isTrue();
            assertThat(field.getWidgets().getFirst().getAppearance()).isNotNull();
        }

        mockMvc.perform(multipart("/api/v1/pdf/pro/sign")
                        .file(new MockMultipartFile("file", "a.pdf", "application/pdf", pdfA))
                        .param("signerName", "ReadNext Test User")
                        .param("reason", "Verification")
                        .param("pageNumber", "1")
                        .header("Authorization", "Bearer " + token))
                .andExpect(status().isServiceUnavailable());

        mockMvc.perform(multipart("/api/v1/pdf/pro/sign/verify")
                        .file(new MockMultipartFile("file", "a.pdf", "application/pdf", pdfA))
                        .header("Authorization", "Bearer " + token))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data.hasSignatures").value(false))
                .andExpect(jsonPath("$.data.signatures").isEmpty());
    }

    @Test
    void splitRejectsPdfWithoutPages() throws Exception {
        assertThatThrownBy(() -> pdfService.splitByRanges(createEmptyPdf(), "all"))
                .isInstanceOfSatisfying(ApiException.class, error ->
                        assertThat(error.getErrorCode()).isEqualTo("EMPTY_PDF"));
    }

    @Test
    void splitPreservesPageContentAndRequestedGrouping() throws Exception {
        byte[] source;
        try (PDDocument doc = new PDDocument(); ByteArrayOutputStream out = new ByteArrayOutputStream()) {
            for (String line : new String[]{"Page one text", "Page two text", "Page three text"}) {
                PDPage page = new PDPage();
                doc.addPage(page);
                try (PDPageContentStream stream = new PDPageContentStream(doc, page)) {
                    stream.beginText();
                    stream.setFont(new PDType1Font(Standard14Fonts.FontName.HELVETICA), 14);
                    stream.newLineAtOffset(72, 700);
                    stream.showText(line);
                    stream.endText();
                }
            }
            doc.save(out);
            source = out.toByteArray();
        }

        var parts = pdfService.splitByRanges(source, "1-2,3");

        assertThat(parts).hasSize(2);
        try (PDDocument firstPart = Loader.loadPDF(parts.get(0));
             PDDocument secondPart = Loader.loadPDF(parts.get(1))) {
            assertThat(firstPart.getNumberOfPages()).isEqualTo(2);
            assertThat(secondPart.getNumberOfPages()).isEqualTo(1);
        }
        assertThat(pdfService.extractText(parts.get(0))).contains("Page one text", "Page two text");
        assertThat(pdfService.extractText(parts.get(1))).contains("Page three text");
    }

    @Test
    void splitEndpointReturnsReadablePdfFilesInAZipArchive() throws Exception {
        MvcResult registration = mockMvc.perform(post("/api/auth/register")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {"username":"split_api_tester","password":"password123","confirmPassword":"password123"}
                                """))
                .andExpect(status().isCreated())
                .andReturn();
        String token = objectMapper.readTree(registration.getResponse().getContentAsString())
                .path("data").path("accessToken").asText();
        byte[] source = createMultiPagePdf("Split API page one", "Split API page two");

        byte[] archive = mockMvc.perform(multipart("/api/v1/pdf/split")
                        .file(new MockMultipartFile("file", "source.pdf", "application/pdf", source))
                        .param("ranges", "1,2")
                        .header("Authorization", "Bearer " + token))
                .andExpect(status().isOk())
                .andReturn().getResponse().getContentAsByteArray();

        assertThat(archive[0]).isEqualTo((byte) 'P');
        assertThat(archive[1]).isEqualTo((byte) 'K');
        List<byte[]> splitParts = new ArrayList<>();
        try (ZipInputStream zip = new ZipInputStream(new ByteArrayInputStream(archive))) {
            while (zip.getNextEntry() != null) {
                splitParts.add(zip.readAllBytes());
            }
        }
        assertThat(splitParts).hasSize(2);
        for (byte[] part : splitParts) {
            try (PDDocument pdf = Loader.loadPDF(part)) {
                assertThat(pdf.getNumberOfPages()).isEqualTo(1);
            }
        }
        assertThat(pdfService.extractText(splitParts.get(0))).contains("Split API page one");
        assertThat(pdfService.extractText(splitParts.get(1))).contains("Split API page two");
    }

    @Test
    void fillingARequiredFormFieldRejectsBlankValues() throws Exception {
        assertThatThrownBy(() -> pdfService.createOrFillForm(
                createSamplePdf("Form source"),
                java.util.List.of(java.util.Map.of(
                        "name", "customer_name",
                        "label", "Customer name",
                        "required", true,
                        "page", 1,
                        "x", 36,
                        "y", 700,
                        "w", 523,
                        "h", 24
                )),
                java.util.Map.of("customer_name", "")
        )).isInstanceOfSatisfying(ApiException.class, error ->
                assertThat(error.getErrorCode()).isEqualTo("REQUIRED_FORM_FIELD"));
    }

    @Test
    void normalizedFormFieldsFitSmallPagesAndRemainFilled() throws Exception {
        byte[] source;
        try (PDDocument doc = new PDDocument(); ByteArrayOutputStream out = new ByteArrayOutputStream()) {
            doc.addPage(new PDPage(new PDRectangle(298, 420)));
            doc.save(out);
            source = out.toByteArray();
        }
        byte[] output = pdfService.createOrFillForm(
                source,
                java.util.List.of(java.util.Map.of(
                        "name", "recipient",
                        "label", "Recipient",
                        "required", true,
                        "page", 1,
                        "xRatio", 0.06,
                        "yTopRatio", 0.033,
                        "wRatio", 0.85,
                        "hRatio", 0.03
                )),
                java.util.Map.of("recipient", "Ada")
        );

        try (PDDocument document = Loader.loadPDF(output)) {
            var field = document.getDocumentCatalog().getAcroForm().getField("recipient");
            var bounds = field.getWidgets().getFirst().getRectangle();
            assertThat(field.getValueAsString()).isEqualTo("Ada");
            assertThat(bounds.getLowerLeftX()).isGreaterThanOrEqualTo(0);
            assertThat(bounds.getUpperRightX()).isLessThanOrEqualTo(298);
            assertThat(bounds.getLowerLeftY()).isGreaterThanOrEqualTo(0);
            assertThat(bounds.getUpperRightY()).isLessThanOrEqualTo(420);
        }
    }

    @Test
    void ocrReportsAvailabilityAndClearlyLabelsEmbeddedTextFallback() throws Exception {
        String sampleText = "ReadNext OCR fallback sample";
        ProDtos.OcrResultDto result = pdfService.runOcr(createSamplePdf(sampleText), "eng");

        assertThat(result.language()).isEqualTo("eng");
        assertThat(result.engineAvailable()).isEqualTo("Tesseract OCR".equals(result.engineName()));
        if (result.engineAvailable()) {
            assertThat(result.note()).contains("OCR completed via Tesseract");
        } else {
            assertThat(result.engineName()).isEqualTo("Embedded PDF Fallback");
            assertThat(result.extractedText()).contains(sampleText);
            assertThat(result.note()).contains("Tesseract OCR is unavailable");
        }

        assertThatThrownBy(() -> pdfService.runOcr(createSamplePdf(sampleText), "unsupported"))
                .isInstanceOfSatisfying(ApiException.class, error ->
                        assertThat(error.getErrorCode()).isEqualTo("UNSUPPORTED_OCR_LANGUAGE"));
    }

    @Test
    void protectAndUnlockValidatePasswordsAndPermissionsStrictly() throws Exception {
        byte[] sample = createMultiPagePdf("Page One Secret", "Page Two Secret");

        // Owner-only restrictions (openable without user password, print/copy disallowed)
        byte[] ownerRestricted = pdfService.protectWithPasswordAndPermissions(
                sample, "ownerSecret", "", false, false, false
        );
        try (PDDocument probe = Loader.loadPDF(ownerRestricted)) {
            assertThat(probe.isEncrypted()).isTrue();
            assertThat(probe.getCurrentAccessPermission().canPrint()).isFalse();
            assertThat(probe.getCurrentAccessPermission().canExtractContent()).isFalse();
            assertThat(probe.getCurrentAccessPermission().canModify()).isFalse();
        }

        // Wrong password and blank password must NOT unlock
        assertThatThrownBy(() -> pdfService.unlock(ownerRestricted, ""))
                .isInstanceOfSatisfying(ApiException.class, e ->
                        assertThat(e.getErrorCode()).isEqualTo("PASSWORD_REQUIRED"));
        assertThatThrownBy(() -> pdfService.unlock(ownerRestricted, "wrongPassword"))
                .isInstanceOf(ApiException.class);

        // Correct owner password unlocks and preserves pages
        byte[] unlocked = pdfService.unlock(ownerRestricted, "ownerSecret");
        try (PDDocument dec = Loader.loadPDF(unlocked)) {
            assertThat(dec.isEncrypted()).isFalse();
            assertThat(dec.getNumberOfPages()).isEqualTo(2);
        }

        // Full user + owner password protection
        byte[] userProtected = pdfService.protectWithPasswordAndPermissions(
                sample, "owner99", "open99", true, false, false
        );
        assertThatThrownBy(() -> Loader.loadPDF(userProtected, "badPass"))
                .isInstanceOf(Exception.class);
        assertThatThrownBy(() -> pdfService.unlock(userProtected, "badPass"))
                .isInstanceOfSatisfying(ApiException.class, e ->
                        assertThat(e.getErrorCode()).isEqualTo("UNLOCK_FAILED"));

        byte[] unlockedByOwner = pdfService.unlock(userProtected, "owner99");
        try (PDDocument dec = Loader.loadPDF(unlockedByOwner)) {
            assertThat(dec.isEncrypted()).isFalse();
            assertThat(dec.getNumberOfPages()).isEqualTo(2);
        }
    }
}
