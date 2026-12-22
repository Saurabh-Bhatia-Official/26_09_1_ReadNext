package com.readnext.service;

import com.readnext.dto.ProDtos;

import java.util.List;
import java.util.Map;

public interface PdfOperationsService {
    byte[] merge(List<byte[]> pdfFiles);
    List<byte[]> splitByRanges(byte[] pdfBytes, String rangesSpec);
    byte[] compress(byte[] pdfBytes, String preset);
    byte[] rotate(byte[] pdfBytes, List<Integer> oneBasedPages, int degrees);
    byte[] extractPages(byte[] pdfBytes, List<Integer> oneBasedPages);
    byte[] reorderOrDeletePages(byte[] pdfBytes, List<Integer> oneBasedOrder);
    byte[] addWatermark(byte[] pdfBytes, String text, double opacity, float fontSize, String position);
    byte[] addPageNumbersAndHeaderFooter(byte[] pdfBytes, String headerText, String footerText, boolean includePageNumbers, String position);
    byte[] protectWithPasswordAndPermissions(
            byte[] pdfBytes,
            String ownerPassword,
            String userPassword,
            boolean allowPrint,
            boolean allowCopy,
            boolean allowModify
    );
    byte[] unlock(byte[] pdfBytes, String password);

    // Pro operations
    byte[] applyDigitalSignature(
            byte[] pdfBytes,
            String signerName,
            String reason,
            int pageNumber,
            float x,
            float y,
            byte[] signaturePngBytes
    );
    ProDtos.PdfSignatureVerificationDto verifyDigitalSignatures(byte[] pdfBytes);
    ProDtos.OcrResultDto runOcr(byte[] fileBytes, String language);
    byte[] convertPdfToOffice(byte[] pdfBytes, String targetFormat);
    ProDtos.PdfCompareResultDto comparePdfs(byte[] leftPdf, byte[] rightPdf);
    ProDtos.PdfRepairResultDto repairPdf(byte[] pdfBytes);
    byte[] applyRedactions(byte[] pdfBytes, List<Map<String, Object>> boxes);
    byte[] createOrFillForm(byte[] pdfBytes, List<Map<String, Object>> fields, Map<String, String> values);
    String extractText(byte[] pdfBytes);
}
