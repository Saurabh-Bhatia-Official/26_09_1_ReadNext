package com.readnext.controller;

import com.fasterxml.jackson.core.type.TypeReference;
import com.fasterxml.jackson.databind.ObjectMapper;
import com.readnext.dto.ApiResponse;
import com.readnext.dto.ProDtos;
import com.readnext.security.UserPrincipal;
import com.readnext.service.PdfOperationsService;
import com.readnext.service.SubscriptionService;
import org.springframework.http.HttpHeaders;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.web.bind.annotation.*;
import org.springframework.web.multipart.MultipartFile;

import java.io.ByteArrayOutputStream;
import java.io.IOException;
import java.util.*;
import java.util.zip.ZipEntry;
import java.util.zip.ZipOutputStream;

@RestController
@RequestMapping("/api/v1/pdf")
public class PdfOperationsController {
    private final PdfOperationsService pdfService;
    private final SubscriptionService subscriptionService;
    private final ObjectMapper objectMapper;

    public PdfOperationsController(
            PdfOperationsService pdfService,
            SubscriptionService subscriptionService,
            ObjectMapper objectMapper
    ) {
        this.pdfService = pdfService;
        this.subscriptionService = subscriptionService;
        this.objectMapper = objectMapper;
    }

    @PostMapping(value = "/merge", consumes = MediaType.MULTIPART_FORM_DATA_VALUE)
    public ResponseEntity<byte[]> merge(@RequestPart("files") List<MultipartFile> files) throws IOException {
        List<byte[]> inputs = new ArrayList<>();
        for (MultipartFile f : files) inputs.add(f.getBytes());
        return pdfResponse(pdfService.merge(inputs), "merged.pdf");
    }

    @PostMapping(value = "/split", consumes = MediaType.MULTIPART_FORM_DATA_VALUE)
    public ResponseEntity<byte[]> split(
            @RequestPart("file") MultipartFile file,
            @RequestParam(defaultValue = "all") String ranges
    ) throws IOException {
        List<byte[]> parts = pdfService.splitByRanges(file.getBytes(), ranges);
        if (parts.size() == 1) {
            return pdfResponse(parts.get(0), "split_part_1.pdf");
        }
        ByteArrayOutputStream zipOut = new ByteArrayOutputStream();
        try (ZipOutputStream zos = new ZipOutputStream(zipOut)) {
            for (int i = 0; i < parts.size(); i++) {
                zos.putNextEntry(new ZipEntry("split_part_" + (i + 1) + ".pdf"));
                zos.write(parts.get(i));
                zos.closeEntry();
            }
        }
        return ResponseEntity.ok()
                .header(HttpHeaders.CONTENT_DISPOSITION, "attachment; filename=split_parts.zip")
                .contentType(MediaType.APPLICATION_OCTET_STREAM)
                .body(zipOut.toByteArray());
    }

    @PostMapping(value = "/compress", consumes = MediaType.MULTIPART_FORM_DATA_VALUE)
    public ResponseEntity<byte[]> compress(
            @RequestPart("file") MultipartFile file,
            @RequestParam(defaultValue = "medium") String preset
    ) throws IOException {
        return pdfResponse(pdfService.compress(file.getBytes(), preset), "compressed.pdf");
    }

    @PostMapping(value = "/rotate", consumes = MediaType.MULTIPART_FORM_DATA_VALUE)
    public ResponseEntity<byte[]> rotate(
            @RequestPart("file") MultipartFile file,
            @RequestParam(defaultValue = "90") int degrees,
            @RequestParam(required = false) List<Integer> pages
    ) throws IOException {
        return pdfResponse(pdfService.rotate(file.getBytes(), pages, degrees), "rotated.pdf");
    }

    @PostMapping(value = "/extract", consumes = MediaType.MULTIPART_FORM_DATA_VALUE)
    public ResponseEntity<byte[]> extract(
            @RequestPart("file") MultipartFile file,
            @RequestParam List<Integer> pages
    ) throws IOException {
        return pdfResponse(pdfService.extractPages(file.getBytes(), pages), "extracted.pdf");
    }

    @PostMapping(value = "/reorder", consumes = MediaType.MULTIPART_FORM_DATA_VALUE)
    public ResponseEntity<byte[]> reorder(
            @RequestPart("file") MultipartFile file,
            @RequestParam List<Integer> pages
    ) throws IOException {
        return pdfResponse(pdfService.reorderOrDeletePages(file.getBytes(), pages), "reordered.pdf");
    }

    @PostMapping(value = "/watermark", consumes = MediaType.MULTIPART_FORM_DATA_VALUE)
    public ResponseEntity<byte[]> watermark(
            @RequestPart("file") MultipartFile file,
            @RequestParam String text,
            @RequestParam(defaultValue = "0.28") double opacity,
            @RequestParam(defaultValue = "42") float fontSize,
            @RequestParam(defaultValue = "diagonal") String position
    ) throws IOException {
        return pdfResponse(pdfService.addWatermark(file.getBytes(), text, opacity, fontSize, position), "watermarked.pdf");
    }

    @PostMapping(value = "/header-footer", consumes = MediaType.MULTIPART_FORM_DATA_VALUE)
    public ResponseEntity<byte[]> headerFooter(
            @RequestPart("file") MultipartFile file,
            @RequestParam(required = false) String headerText,
            @RequestParam(required = false) String footerText,
            @RequestParam(defaultValue = "true") boolean includePageNumbers,
            @RequestParam(defaultValue = "bottom-right") String position
    ) throws IOException {
        return pdfResponse(
                pdfService.addPageNumbersAndHeaderFooter(file.getBytes(), headerText, footerText, includePageNumbers, position),
                "numbered.pdf"
        );
    }

    @PostMapping(value = "/protect", consumes = MediaType.MULTIPART_FORM_DATA_VALUE)
    public ResponseEntity<byte[]> protect(
            @RequestPart("file") MultipartFile file,
            @RequestParam(required = false) String ownerPassword,
            @RequestParam(required = false) String userPassword,
            @RequestParam(defaultValue = "true") boolean allowPrint,
            @RequestParam(defaultValue = "true") boolean allowCopy,
            @RequestParam(defaultValue = "false") boolean allowModify
    ) throws IOException {
        return pdfResponse(
                pdfService.protectWithPasswordAndPermissions(file.getBytes(), ownerPassword, userPassword, allowPrint, allowCopy, allowModify),
                "protected.pdf"
        );
    }

    @PostMapping(value = "/unlock", consumes = MediaType.MULTIPART_FORM_DATA_VALUE)
    public ResponseEntity<byte[]> unlock(
            @RequestPart("file") MultipartFile file,
            @RequestParam String password
    ) throws IOException {
        return pdfResponse(pdfService.unlock(file.getBytes(), password), "unlocked.pdf");
    }

    @PostMapping(value = "/extract-text", consumes = MediaType.MULTIPART_FORM_DATA_VALUE)
    public ApiResponse<Map<String, String>> extractText(@RequestPart("file") MultipartFile file) throws IOException {
        return ApiResponse.ok(Map.of("text", pdfService.extractText(file.getBytes())));
    }

    // Pro PDF Endpoints (enforcing Pro plan on backend)

    @PostMapping(value = "/pro/sign", consumes = MediaType.MULTIPART_FORM_DATA_VALUE)
    public ResponseEntity<byte[]> sign(
            @AuthenticationPrincipal UserPrincipal principal,
            @RequestPart("file") MultipartFile file,
            @RequestParam String signerName,
            @RequestParam(defaultValue = "Approved") String reason,
            @RequestParam(defaultValue = "1") int pageNumber,
            @RequestParam(defaultValue = "350") float x,
            @RequestParam(defaultValue = "48") float y,
            @RequestPart(value = "signature", required = false) MultipartFile signature
    ) throws IOException {
        subscriptionService.requireProPlan(principal.userId(), "Digital Signature");
        return pdfResponse(
                pdfService.applyDigitalSignature(
                        file.getBytes(),
                        signerName,
                        reason,
                        pageNumber,
                        x,
                        y,
                        signature == null ? null : signature.getBytes()
                ),
                "signed.pdf"
        );
    }

    @PostMapping(value = "/pro/sign/verify", consumes = MediaType.MULTIPART_FORM_DATA_VALUE)
    public ApiResponse<ProDtos.PdfSignatureVerificationDto> verifySignatures(
            @AuthenticationPrincipal UserPrincipal principal,
            @RequestPart("file") MultipartFile file
    ) throws IOException {
        subscriptionService.requireProPlan(principal.userId(), "Digital Signature");
        return ApiResponse.ok(pdfService.verifyDigitalSignatures(file.getBytes()));
    }

    @PostMapping(value = "/pro/ocr", consumes = MediaType.MULTIPART_FORM_DATA_VALUE)
    public ApiResponse<ProDtos.OcrResultDto> ocr(
            @AuthenticationPrincipal UserPrincipal principal,
            @RequestPart("file") MultipartFile file,
            @RequestParam(defaultValue = "eng") String language
    ) throws IOException {
        subscriptionService.requireProPlan(principal.userId(), "Smart OCR");
        return ApiResponse.ok(pdfService.runOcr(file.getBytes(), language));
    }

    @PostMapping(value = "/pro/convert", consumes = MediaType.MULTIPART_FORM_DATA_VALUE)
    public ResponseEntity<byte[]> convertToOffice(
            @AuthenticationPrincipal UserPrincipal principal,
            @RequestPart("file") MultipartFile file,
            @RequestParam(defaultValue = "docx") String format
    ) throws IOException {
        subscriptionService.requireProPlan(principal.userId(), "PDF to Office Conversion");
        byte[] converted = pdfService.convertPdfToOffice(file.getBytes(), format);
        String ext = switch (format.toLowerCase()) {
            case "xlsx", "excel" -> "xlsx";
            case "pptx", "powerpoint" -> "pptx";
            default -> "docx";
        };
        return ResponseEntity.ok()
                .header(HttpHeaders.CONTENT_DISPOSITION, "attachment; filename=converted." + ext)
                .contentType(MediaType.APPLICATION_OCTET_STREAM)
                .body(converted);
    }

    @PostMapping(value = "/pro/compare", consumes = MediaType.MULTIPART_FORM_DATA_VALUE)
    public ApiResponse<ProDtos.PdfCompareResultDto> compare(
            @AuthenticationPrincipal UserPrincipal principal,
            @RequestPart("left") MultipartFile left,
            @RequestPart("right") MultipartFile right
    ) throws IOException {
        subscriptionService.requireProPlan(principal.userId(), "Compare PDFs");
        return ApiResponse.ok(pdfService.comparePdfs(left.getBytes(), right.getBytes()));
    }

    @PostMapping(value = "/pro/repair", consumes = MediaType.MULTIPART_FORM_DATA_VALUE)
    public ApiResponse<ProDtos.PdfRepairResultDto> repair(
            @AuthenticationPrincipal UserPrincipal principal,
            @RequestPart("file") MultipartFile file
    ) throws IOException {
        subscriptionService.requireProPlan(principal.userId(), "Repair PDF");
        return ApiResponse.ok(pdfService.repairPdf(file.getBytes()));
    }

    @PostMapping(value = "/pro/redact", consumes = MediaType.MULTIPART_FORM_DATA_VALUE)
    public ResponseEntity<byte[]> redact(
            @AuthenticationPrincipal UserPrincipal principal,
            @RequestPart("file") MultipartFile file,
            @RequestParam String boxesJson
    ) throws IOException {
        subscriptionService.requireProPlan(principal.userId(), "Redact & Secure Pro");
        List<Map<String, Object>> boxes = objectMapper.readValue(boxesJson, new TypeReference<>() {});
        return pdfResponse(pdfService.applyRedactions(file.getBytes(), boxes), "redacted.pdf");
    }

    @PostMapping(value = "/pro/forms", consumes = MediaType.MULTIPART_FORM_DATA_VALUE)
    public ResponseEntity<byte[]> forms(
            @AuthenticationPrincipal UserPrincipal principal,
            @RequestPart("file") MultipartFile file,
            @RequestParam(defaultValue = "[]") String fieldsJson,
            @RequestParam(defaultValue = "{}") String valuesJson
    ) throws IOException {
        subscriptionService.requireProPlan(principal.userId(), "Form Fill & Create Forms");
        List<Map<String, Object>> fields = objectMapper.readValue(fieldsJson, new TypeReference<>() {});
        Map<String, String> values = objectMapper.readValue(valuesJson, new TypeReference<>() {});
        return pdfResponse(pdfService.createOrFillForm(file.getBytes(), fields, values), "form_output.pdf");
    }

    private ResponseEntity<byte[]> pdfResponse(byte[] bytes, String fileName) {
        return ResponseEntity.ok()
                .header(HttpHeaders.CONTENT_DISPOSITION, "attachment; filename=" + fileName)
                .contentType(MediaType.APPLICATION_PDF)
                .body(bytes);
    }
}
