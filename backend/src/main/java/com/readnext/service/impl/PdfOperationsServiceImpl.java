package com.readnext.service.impl;

import com.readnext.dto.ProDtos;
import com.readnext.exception.ApiException;
import com.readnext.service.PdfOperationsService;
import org.apache.pdfbox.Loader;
import org.apache.pdfbox.cos.COSName;
import org.apache.pdfbox.io.RandomAccessReadBuffer;
import org.apache.pdfbox.multipdf.PDFMergerUtility;
import org.apache.pdfbox.pdmodel.PDDocument;
import org.apache.pdfbox.pdmodel.PDPage;
import org.apache.pdfbox.pdmodel.PDPageContentStream;
import org.apache.pdfbox.pdmodel.PDResources;
import org.apache.pdfbox.pdmodel.common.PDRectangle;
import org.apache.pdfbox.pdmodel.encryption.AccessPermission;
import org.apache.pdfbox.pdmodel.encryption.StandardProtectionPolicy;
import org.apache.pdfbox.pdmodel.font.PDType1Font;
import org.apache.pdfbox.pdmodel.font.Standard14Fonts;
import org.apache.pdfbox.pdmodel.graphics.image.LosslessFactory;
import org.apache.pdfbox.pdmodel.graphics.image.PDImageXObject;
import org.apache.pdfbox.pdmodel.graphics.state.PDExtendedGraphicsState;
import org.apache.pdfbox.pdmodel.interactive.annotation.PDAnnotationWidget;
import org.apache.pdfbox.pdmodel.interactive.form.PDAcroForm;
import org.apache.pdfbox.pdmodel.interactive.form.PDField;
import org.apache.pdfbox.pdmodel.interactive.form.PDTextField;
import org.apache.pdfbox.rendering.PDFRenderer;
import org.apache.pdfbox.text.PDFTextStripper;
import org.apache.pdfbox.util.Matrix;
import org.springframework.stereotype.Service;

import javax.imageio.ImageIO;
import java.awt.Color;
import java.awt.image.BufferedImage;
import java.io.ByteArrayOutputStream;
import java.io.IOException;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Path;
import java.time.Instant;
import java.util.*;
import java.util.concurrent.TimeUnit;
import java.util.zip.ZipEntry;
import java.util.zip.ZipOutputStream;

@Service
public class PdfOperationsServiceImpl implements PdfOperationsService {

    @Override
    public byte[] merge(List<byte[]> pdfFiles) {
        if (pdfFiles == null || pdfFiles.size() < 2) {
            throw ApiException.badRequest("INVALID_INPUT", "At least 2 PDF files are required to merge");
        }
        try (ByteArrayOutputStream out = new ByteArrayOutputStream()) {
            PDFMergerUtility merger = new PDFMergerUtility();
            for (byte[] bytes : pdfFiles) {
                merger.addSource(new RandomAccessReadBuffer(bytes));
            }
            merger.setDestinationStream(out);
            merger.mergeDocuments(null);
            return out.toByteArray();
        } catch (Exception e) {
            throw ApiException.badRequest("MERGE_FAILED", "Failed to merge PDFs: " + e.getMessage());
        }
    }

    @Override
    public List<byte[]> splitByRanges(byte[] pdfBytes, String rangesSpec) {
        try (PDDocument source = Loader.loadPDF(pdfBytes)) {
            int total = source.getNumberOfPages();
            List<List<Integer>> groups = parseRanges(rangesSpec, total);
            List<byte[]> outputs = new ArrayList<>();
            for (List<Integer> group : groups) {
                try (PDDocument part = new PDDocument(); ByteArrayOutputStream out = new ByteArrayOutputStream()) {
                    for (int pageNum : group) {
                        if (pageNum >= 1 && pageNum <= total) {
                            part.importPage(source.getPage(pageNum - 1));
                        }
                    }
                    part.save(out);
                    outputs.add(out.toByteArray());
                }
            }
            return outputs;
        } catch (ApiException ae) {
            throw ae;
        } catch (Exception e) {
            throw ApiException.badRequest("SPLIT_FAILED", "Failed to split PDF: " + e.getMessage());
        }
    }

    @Override
    public byte[] compress(byte[] pdfBytes, String preset) {
        float dpi = switch (preset == null ? "medium" : preset.toLowerCase()) {
            case "high", "extreme" -> 96f;
            case "low", "print" -> 180f;
            default -> 130f;
        };
        try (PDDocument source = Loader.loadPDF(pdfBytes);
             PDDocument outDoc = new PDDocument();
             ByteArrayOutputStream out = new ByteArrayOutputStream()) {
            source.setAllSecurityToBeRemoved(true);
            // First try structural re-save; if preset is high/medium and pages contain heavy graphics, re-encode cleanly
            if ("structural".equalsIgnoreCase(preset)) {
                source.save(out);
                return out.toByteArray();
            }
            PDFRenderer renderer = new PDFRenderer(source);
            for (int i = 0; i < source.getNumberOfPages(); i++) {
                PDRectangle mediaBox = source.getPage(i).getMediaBox();
                BufferedImage img = renderer.renderImageWithDPI(i, dpi);
                PDPage newPage = new PDPage(mediaBox);
                outDoc.addPage(newPage);
                PDImageXObject pdImg = LosslessFactory.createFromImage(outDoc, img);
                try (PDPageContentStream cs = new PDPageContentStream(outDoc, newPage)) {
                    cs.drawImage(pdImg, 0, 0, mediaBox.getWidth(), mediaBox.getHeight());
                }
            }
            outDoc.save(out);
            byte[] compressed = out.toByteArray();
            // Keep whichever is smaller while remaining valid PDF
            if (compressed.length >= pdfBytes.length) {
                try (ByteArrayOutputStream fallback = new ByteArrayOutputStream()) {
                    source.save(fallback);
                    byte[] resaved = fallback.toByteArray();
                    return resaved.length < pdfBytes.length ? resaved : compressed;
                }
            }
            return compressed;
        } catch (Exception e) {
            throw ApiException.badRequest("COMPRESS_FAILED", "Failed to compress PDF: " + e.getMessage());
        }
    }

    @Override
    public byte[] rotate(byte[] pdfBytes, List<Integer> oneBasedPages, int degrees) {
        int normalized = ((degrees % 360) + 360) % 360;
        if (normalized % 90 != 0) {
            throw ApiException.badRequest("INVALID_ROTATION", "Rotation must be a multiple of 90 degrees");
        }
        try (PDDocument doc = Loader.loadPDF(pdfBytes); ByteArrayOutputStream out = new ByteArrayOutputStream()) {
            int total = doc.getNumberOfPages();
            Set<Integer> targets = (oneBasedPages == null || oneBasedPages.isEmpty())
                    ? allPages(total)
                    : new HashSet<>(oneBasedPages);
            for (int p = 1; p <= total; p++) {
                if (targets.contains(p)) {
                    PDPage page = doc.getPage(p - 1);
                    page.setRotation((page.getRotation() + normalized) % 360);
                }
            }
            doc.save(out);
            return out.toByteArray();
        } catch (ApiException ae) {
            throw ae;
        } catch (Exception e) {
            throw ApiException.badRequest("ROTATE_FAILED", "Failed to rotate PDF: " + e.getMessage());
        }
    }

    @Override
    public byte[] extractPages(byte[] pdfBytes, List<Integer> oneBasedPages) {
        return reorderOrDeletePages(pdfBytes, oneBasedPages);
    }

    @Override
    public byte[] reorderOrDeletePages(byte[] pdfBytes, List<Integer> oneBasedOrder) {
        if (oneBasedOrder == null || oneBasedOrder.isEmpty()) {
            throw ApiException.badRequest("INVALID_PAGES", "At least one page number must remain");
        }
        try (PDDocument source = Loader.loadPDF(pdfBytes);
             PDDocument target = new PDDocument();
             ByteArrayOutputStream out = new ByteArrayOutputStream()) {
            int total = source.getNumberOfPages();
            for (int pageNum : oneBasedOrder) {
                if (pageNum < 1 || pageNum > total) {
                    throw ApiException.badRequest("PAGE_OUT_OF_RANGE", "Page " + pageNum + " out of range (1.." + total + ")");
                }
                target.importPage(source.getPage(pageNum - 1));
            }
            target.save(out);
            return out.toByteArray();
        } catch (ApiException ae) {
            throw ae;
        } catch (Exception e) {
            throw ApiException.badRequest("PAGE_REORDER_FAILED", "Failed to update PDF pages: " + e.getMessage());
        }
    }

    @Override
    public byte[] addWatermark(byte[] pdfBytes, String text, double opacity, float fontSize, String position) {
        if (text == null || text.isBlank()) {
            throw ApiException.badRequest("INVALID_WATERMARK", "Watermark text is required");
        }
        float alpha = (float) Math.max(0.05, Math.min(1.0, opacity));
        float size = Math.max(12f, Math.min(120f, fontSize > 0 ? fontSize : 42f));
        try (PDDocument doc = Loader.loadPDF(pdfBytes); ByteArrayOutputStream out = new ByteArrayOutputStream()) {
            PDType1Font font = new PDType1Font(Standard14Fonts.FontName.HELVETICA_BOLD);
            for (PDPage page : doc.getPages()) {
                PDRectangle box = page.getMediaBox();
                try (PDPageContentStream cs = new PDPageContentStream(doc, page, PDPageContentStream.AppendMode.APPEND, true, true)) {
                    PDExtendedGraphicsState gs = new PDExtendedGraphicsState();
                    gs.setNonStrokingAlphaConstant(alpha);
                    cs.setGraphicsStateParameters(gs);
                    cs.setNonStrokingColor(new Color(37, 99, 235));
                    cs.setFont(font, size);

                    float textWidth = font.getStringWidth(text) / 1000f * size;
                    float cx = box.getWidth() / 2f;
                    float cy = box.getHeight() / 2f;
                    if ("top".equalsIgnoreCase(position)) {
                        cy = box.getHeight() - 72f;
                    } else if ("bottom".equalsIgnoreCase(position)) {
                        cy = 64f;
                    }
                    cs.beginText();
                    if ("diagonal".equalsIgnoreCase(position) || position == null || "center".equalsIgnoreCase(position)) {
                        Matrix m = Matrix.getRotateInstance(Math.toRadians(35), cx - textWidth / 2.4f, cy - 20f);
                        cs.setTextMatrix(m);
                    } else {
                        cs.newLineAtOffset(Math.max(24f, cx - textWidth / 2f), cy);
                    }
                    cs.showText(text);
                    cs.endText();
                }
            }
            doc.save(out);
            return out.toByteArray();
        } catch (Exception e) {
            throw ApiException.badRequest("WATERMARK_FAILED", "Failed to add watermark: " + e.getMessage());
        }
    }

    @Override
    public byte[] addPageNumbersAndHeaderFooter(byte[] pdfBytes, String headerText, String footerText, boolean includePageNumbers, String position) {
        try (PDDocument doc = Loader.loadPDF(pdfBytes); ByteArrayOutputStream out = new ByteArrayOutputStream()) {
            PDType1Font font = new PDType1Font(Standard14Fonts.FontName.HELVETICA);
            int total = doc.getNumberOfPages();
            for (int i = 0; i < total; i++) {
                PDPage page = doc.getPage(i);
                PDRectangle box = page.getMediaBox();
                try (PDPageContentStream cs = new PDPageContentStream(doc, page, PDPageContentStream.AppendMode.APPEND, true, true)) {
                    cs.setNonStrokingColor(new Color(51, 65, 85));
                    cs.setFont(font, 10f);

                    if (headerText != null && !headerText.isBlank()) {
                        cs.beginText();
                        cs.newLineAtOffset(36f, box.getHeight() - 28f);
                        cs.showText(headerText);
                        cs.endText();
                    }
                    if (footerText != null && !footerText.isBlank()) {
                        cs.beginText();
                        cs.newLineAtOffset(36f, 22f);
                        cs.showText(footerText);
                        cs.endText();
                    }
                    if (includePageNumbers) {
                        String label = "Page " + (i + 1) + " of " + total;
                        float w = font.getStringWidth(label) / 1000f * 10f;
                        float x = switch (position == null ? "bottom-right" : position.toLowerCase()) {
                            case "bottom-left", "top-left" -> 36f;
                            case "bottom-center", "top-center" -> (box.getWidth() - w) / 2f;
                            default -> box.getWidth() - w - 36f;
                        };
                        float y = (position != null && position.toLowerCase().startsWith("top")) ? box.getHeight() - 28f : 22f;
                        cs.beginText();
                        cs.newLineAtOffset(Math.max(24f, x), y);
                        cs.showText(label);
                        cs.endText();
                    }
                }
            }
            doc.save(out);
            return out.toByteArray();
        } catch (Exception e) {
            throw ApiException.badRequest("HEADER_FOOTER_FAILED", "Failed to add page numbers/header/footer: " + e.getMessage());
        }
    }

    @Override
    public byte[] protectWithPasswordAndPermissions(
            byte[] pdfBytes,
            String ownerPassword,
            String userPassword,
            boolean allowPrint,
            boolean allowCopy,
            boolean allowModify
    ) {
        if ((ownerPassword == null || ownerPassword.isBlank()) && (userPassword == null || userPassword.isBlank())) {
            throw ApiException.badRequest("PASSWORD_REQUIRED", "At least a user or owner password is required");
        }
        try (PDDocument doc = Loader.loadPDF(pdfBytes); ByteArrayOutputStream out = new ByteArrayOutputStream()) {
            AccessPermission ap = new AccessPermission();
            ap.setCanPrint(allowPrint);
            ap.setCanPrintFaithful(allowPrint);
            ap.setCanExtractContent(allowCopy);
            ap.setCanModify(allowModify);
            ap.setCanAssembleDocument(allowModify);
            ap.setCanFillInForm(true);

            String effectiveOwner = (ownerPassword != null && !ownerPassword.isBlank()) ? ownerPassword : userPassword;
            String effectiveUser = (userPassword != null) ? userPassword : "";
            StandardProtectionPolicy spp = new StandardProtectionPolicy(effectiveOwner, effectiveUser, ap);
            spp.setEncryptionKeyLength(128);
            doc.protect(spp);
            doc.save(out);
            return out.toByteArray();
        } catch (Exception e) {
            throw ApiException.badRequest("PROTECT_FAILED", "Failed to protect PDF: " + e.getMessage());
        }
    }

    @Override
    public byte[] unlock(byte[] pdfBytes, String password) {
        try (PDDocument doc = Loader.loadPDF(pdfBytes, password == null ? "" : password);
             ByteArrayOutputStream out = new ByteArrayOutputStream()) {
            doc.setAllSecurityToBeRemoved(true);
            doc.save(out);
            return out.toByteArray();
        } catch (Exception e) {
            throw ApiException.badRequest("UNLOCK_FAILED", "Invalid password or unable to decrypt PDF: " + e.getMessage());
        }
    }

    @Override
    public byte[] applyDigitalSignature(byte[] pdfBytes, String signerName, String reason, int pageNumber, float x, float y) {
        if (signerName == null || signerName.isBlank()) {
            throw ApiException.badRequest("SIGNER_REQUIRED", "Signer name is required");
        }
        try (PDDocument doc = Loader.loadPDF(pdfBytes); ByteArrayOutputStream out = new ByteArrayOutputStream()) {
            int idx = Math.max(0, Math.min(doc.getNumberOfPages() - 1, pageNumber - 1));
            PDPage page = doc.getPage(idx);
            PDRectangle box = page.getMediaBox();
            float drawX = Math.max(24f, Math.min(box.getWidth() - 210f, x > 0 ? x : box.getWidth() - 230f));
            float drawY = Math.max(24f, Math.min(box.getHeight() - 75f, y > 0 ? y : 48f));

            PDType1Font bold = new PDType1Font(Standard14Fonts.FontName.HELVETICA_BOLD);
            PDType1Font regular = new PDType1Font(Standard14Fonts.FontName.HELVETICA);
            try (PDPageContentStream cs = new PDPageContentStream(doc, page, PDPageContentStream.AppendMode.APPEND, true, true)) {
                cs.setStrokingColor(new Color(29, 78, 216));
                cs.setNonStrokingColor(new Color(239, 246, 255));
                cs.addRect(drawX, drawY, 195f, 54f);
                cs.fillAndStroke();

                cs.setNonStrokingColor(new Color(15, 23, 42));
                cs.beginText();
                cs.setFont(bold, 10f);
                cs.newLineAtOffset(drawX + 8f, drawY + 38f);
                cs.showText("Signed by: " + signerName);
                cs.endText();

                cs.beginText();
                cs.setFont(regular, 8f);
                cs.newLineAtOffset(drawX + 8f, drawY + 24f);
                cs.showText("Reason: " + (reason == null || reason.isBlank() ? "Approved" : reason));
                cs.endText();

                cs.beginText();
                cs.setFont(regular, 7.5f);
                cs.newLineAtOffset(drawX + 8f, drawY + 11f);
                cs.showText("Timestamp: " + Instant.now().toString());
                cs.endText();
            }
            doc.getDocumentInformation().setCustomMetadataValue("ReadNext-Signed-By", signerName);
            doc.getDocumentInformation().setCustomMetadataValue("ReadNext-Signed-At", Instant.now().toString());
            doc.save(out);
            return out.toByteArray();
        } catch (Exception e) {
            throw ApiException.badRequest("SIGN_FAILED", "Failed to sign PDF: " + e.getMessage());
        }
    }

    @Override
    public ProDtos.OcrResultDto runOcr(byte[] fileBytes, String language) {
        String langCode = switch (language == null ? "eng" : language.toLowerCase()) {
            case "hindi", "hin", "hi" -> "hin";
            case "marathi", "mar", "mr" -> "mar";
            case "all", "eng+hin+mar" -> "eng+hin+mar";
            default -> "eng";
        };
        // 1. Check if Tesseract CLI is installed on the host
        try {
            Process check = new ProcessBuilder("tesseract", "--version").start();
            if (check.waitFor(5, TimeUnit.SECONDS) && check.exitValue() == 0) {
                Path tempDir = Files.createTempDirectory("readnext-ocr-");
                try {
                    Path inputPath = tempDir.resolve("input.bin");
                    StringBuilder combined = new StringBuilder();
                    boolean isPdf = fileBytes.length >= 4 && fileBytes[0] == '%' && fileBytes[1] == 'P';
                    if (isPdf) {
                        try (PDDocument doc = Loader.loadPDF(fileBytes)) {
                            PDFRenderer renderer = new PDFRenderer(doc);
                            int pages = Math.min(doc.getNumberOfPages(), 20);
                            for (int i = 0; i < pages; i++) {
                                BufferedImage img = renderer.renderImageWithDPI(i, 200f);
                                Path pageImg = tempDir.resolve("page_" + i + ".png");
                                ImageIO.write(img, "png", pageImg.toFile());
                                combined.append("--- Page ").append(i + 1).append(" ---\n")
                                        .append(invokeTesseract(pageImg, langCode)).append("\n");
                            }
                        }
                    } else {
                        Files.write(inputPath, fileBytes);
                        combined.append(invokeTesseract(inputPath, langCode));
                    }
                    return new ProDtos.OcrResultDto(langCode, true, "Tesseract OCR", combined.toString().trim(),
                            "OCR completed via Tesseract (" + langCode + ")");
                } finally {
                    deleteRecursively(tempDir);
                }
            }
        } catch (Exception ignored) {
            // Tesseract not available on PATH; continue to embedded-text check
        }

        // 2. Fallback: extract embedded PDF text if present and clearly report OCR engine availability
        String embedded = "";
        if (fileBytes.length >= 4 && fileBytes[0] == '%' && fileBytes[1] == 'P') {
            embedded = extractText(fileBytes);
        }
        String note = "Tesseract OCR binary with traineddata (" + langCode + ") is not installed on the server host. " +
                (embedded.isBlank()
                        ? "No embedded text stream was found in this scanned file."
                        : "Returned embedded PDF text stream as fallback.");
        return new ProDtos.OcrResultDto(langCode, false, "Embedded PDF Fallback", embedded, note);
    }

    @Override
    public byte[] convertPdfToOffice(byte[] pdfBytes, String targetFormat) {
        String fmt = targetFormat == null ? "docx" : targetFormat.toLowerCase();
        try (PDDocument doc = Loader.loadPDF(pdfBytes)) {
            PDFTextStripper stripper = new PDFTextStripper();
            List<String> pageTexts = new ArrayList<>();
            for (int i = 1; i <= doc.getNumberOfPages(); i++) {
                stripper.setStartPage(i);
                stripper.setEndPage(i);
                pageTexts.add(stripper.getText(doc));
            }
            return switch (fmt) {
                case "docx", "word" -> buildDocx(pageTexts);
                case "xlsx", "excel" -> buildXlsx(pageTexts);
                case "pptx", "powerpoint" -> buildPptx(pageTexts);
                default -> throw ApiException.badRequest("UNSUPPORTED_FORMAT", "Supported formats: docx, xlsx, pptx");
            };
        } catch (ApiException ae) {
            throw ae;
        } catch (Exception e) {
            throw ApiException.badRequest("CONVERT_FAILED", "Failed to convert PDF to " + fmt + ": " + e.getMessage());
        }
    }

    @Override
    public ProDtos.PdfCompareResultDto comparePdfs(byte[] leftPdf, byte[] rightPdf) {
        try (PDDocument left = Loader.loadPDF(leftPdf); PDDocument right = Loader.loadPDF(rightPdf)) {
            int leftCount = left.getNumberOfPages();
            int rightCount = right.getNumberOfPages();
            int max = Math.max(leftCount, rightCount);
            PDFTextStripper stripper = new PDFTextStripper();
            List<ProDtos.PageDifference> diffs = new ArrayList<>();
            int changed = 0;

            for (int p = 1; p <= max; p++) {
                String lt = "";
                String rt = "";
                if (p <= leftCount) {
                    stripper.setStartPage(p);
                    stripper.setEndPage(p);
                    lt = stripper.getText(left).trim();
                }
                if (p <= rightCount) {
                    stripper.setStartPage(p);
                    stripper.setEndPage(p);
                    rt = stripper.getText(right).trim();
                }
                boolean same = lt.equals(rt);
                if (!same) changed++;
                Set<String> leftLines = new LinkedHashSet<>(Arrays.asList(lt.split("\\R")));
                Set<String> rightLines = new LinkedHashSet<>(Arrays.asList(rt.split("\\R")));
                int added = (int) rightLines.stream().filter(l -> !l.isBlank() && !leftLines.contains(l)).count();
                int removed = (int) leftLines.stream().filter(l -> !l.isBlank() && !rightLines.contains(l)).count();
                diffs.add(new ProDtos.PageDifference(
                        p,
                        same,
                        lt.substring(0, Math.min(240, lt.length())),
                        rt.substring(0, Math.min(240, rt.length())),
                        added,
                        removed
                ));
            }
            return new ProDtos.PdfCompareResultDto(leftCount, rightCount, max, changed, diffs);
        } catch (Exception e) {
            throw ApiException.badRequest("COMPARE_FAILED", "Failed to compare PDFs: " + e.getMessage());
        }
    }

    @Override
    public ProDtos.PdfRepairResultDto repairPdf(byte[] pdfBytes) {
        if (pdfBytes == null || pdfBytes.length < 8) {
            return new ProDtos.PdfRepairResultDto(false, 0, "File is too small or empty to be a valid PDF.", 0L, null);
        }
        try (PDDocument doc = Loader.loadPDF(pdfBytes);
             PDDocument clean = new PDDocument();
             ByteArrayOutputStream out = new ByteArrayOutputStream()) {
            int recovered = 0;
            for (PDPage page : doc.getPages()) {
                clean.importPage(page);
                recovered++;
            }
            clean.save(out);
            byte[] repairedBytes = out.toByteArray();
            return new ProDtos.PdfRepairResultDto(
                    true,
                    recovered,
                    "PDF structure rebuilt and cross-reference table normalized (" + recovered + " pages recovered).",
                    repairedBytes.length,
                    Base64.getEncoder().encodeToString(repairedBytes)
            );
        } catch (Exception e) {
            return new ProDtos.PdfRepairResultDto(
                    false,
                    0,
                    "PDF could not be recovered automatically: " + e.getMessage(),
                    0L,
                    null
            );
        }
    }

    @Override
    public byte[] applyRedactions(byte[] pdfBytes, List<Map<String, Object>> boxes) {
        if (boxes == null || boxes.isEmpty()) {
            throw ApiException.badRequest("REDACTION_BOXES_REQUIRED", "At least one redaction region is required");
        }
        try (PDDocument source = Loader.loadPDF(pdfBytes);
             PDDocument outDoc = new PDDocument();
             ByteArrayOutputStream out = new ByteArrayOutputStream()) {
            // Permanent raster-flattened redaction: paints black boxes onto rendered pages so underlying text streams cannot be recovered.
            PDFRenderer renderer = new PDFRenderer(source);
            for (int i = 0; i < source.getNumberOfPages(); i++) {
                PDRectangle mediaBox = source.getPage(i).getMediaBox();
                BufferedImage img = renderer.renderImageWithDPI(i, 150f);
                var g = img.createGraphics();
                g.setColor(Color.BLACK);
                int pageNum = i + 1;
                for (Map<String, Object> b : boxes) {
                    int targetPage = ((Number) b.getOrDefault("page", pageNum)).intValue();
                    if (targetPage != pageNum) continue;
                    double rx = ((Number) b.getOrDefault("x", 0.1)).doubleValue();
                    double ry = ((Number) b.getOrDefault("y", 0.1)).doubleValue();
                    double rw = ((Number) b.getOrDefault("w", 0.3)).doubleValue();
                    double rh = ((Number) b.getOrDefault("h", 0.08)).doubleValue();
                    int px = (int) Math.round(rx * img.getWidth());
                    int py = (int) Math.round(ry * img.getHeight());
                    int pw = Math.max(4, (int) Math.round(rw * img.getWidth()));
                    int ph = Math.max(4, (int) Math.round(rh * img.getHeight()));
                    g.fillRect(px, py, pw, ph);
                }
                g.dispose();

                PDPage newPage = new PDPage(mediaBox);
                outDoc.addPage(newPage);
                PDImageXObject pdImg = LosslessFactory.createFromImage(outDoc, img);
                try (PDPageContentStream cs = new PDPageContentStream(outDoc, newPage)) {
                    cs.drawImage(pdImg, 0, 0, mediaBox.getWidth(), mediaBox.getHeight());
                }
            }
            outDoc.save(out);
            return out.toByteArray();
        } catch (ApiException ae) {
            throw ae;
        } catch (Exception e) {
            throw ApiException.badRequest("REDACT_FAILED", "Failed to apply redactions: " + e.getMessage());
        }
    }

    @Override
    public byte[] createOrFillForm(byte[] pdfBytes, List<Map<String, Object>> fields, Map<String, String> values) {
        try (PDDocument doc = Loader.loadPDF(pdfBytes); ByteArrayOutputStream out = new ByteArrayOutputStream()) {
            PDAcroForm acroForm = doc.getDocumentCatalog().getAcroForm();
            if (acroForm == null) {
                acroForm = new PDAcroForm(doc);
                PDResources resources = new PDResources();
                resources.put(COSName.getPDFName("Helv"), new PDType1Font(Standard14Fonts.FontName.HELVETICA));
                acroForm.setDefaultResources(resources);
                acroForm.setDefaultAppearance("/Helv 11 Tf 0 g");
                doc.getDocumentCatalog().setAcroForm(acroForm);
            }
            if (fields != null) {
                for (Map<String, Object> f : fields) {
                    String name = String.valueOf(f.getOrDefault("name", "field_" + UUID.randomUUID().toString().substring(0, 6)));
                    int pageNum = Math.max(1, Math.min(doc.getNumberOfPages(), ((Number) f.getOrDefault("page", 1)).intValue()));
                    float x = ((Number) f.getOrDefault("x", 72)).floatValue();
                    float y = ((Number) f.getOrDefault("y", 650)).floatValue();
                    float w = ((Number) f.getOrDefault("w", 220)).floatValue();
                    float h = ((Number) f.getOrDefault("h", 24)).floatValue();

                    PDTextField textField = new PDTextField(acroForm);
                    textField.setPartialName(name);
                    PDAnnotationWidget widget = textField.getWidgets().get(0);
                    widget.setRectangle(new PDRectangle(x, y, w, h));
                    widget.setPage(doc.getPage(pageNum - 1));
                    doc.getPage(pageNum - 1).getAnnotations().add(widget);
                    acroForm.getFields().add(textField);
                    if (f.containsKey("value") && f.get("value") != null) {
                        textField.setValue(String.valueOf(f.get("value")));
                    }
                }
            }
            if (values != null) {
                for (Map.Entry<String, String> entry : values.entrySet()) {
                    PDField field = acroForm.getField(entry.getKey());
                    if (field != null && entry.getValue() != null) {
                        field.setValue(entry.getValue());
                    }
                }
            }
            doc.save(out);
            return out.toByteArray();
        } catch (Exception e) {
            throw ApiException.badRequest("FORM_FAILED", "Failed to process PDF form: " + e.getMessage());
        }
    }

    @Override
    public String extractText(byte[] pdfBytes) {
        try (PDDocument doc = Loader.loadPDF(pdfBytes)) {
            PDFTextStripper stripper = new PDFTextStripper();
            return stripper.getText(doc);
        } catch (Exception e) {
            return "";
        }
    }

    private String invokeTesseract(Path imagePath, String langCode) throws IOException, InterruptedException {
        Process p = new ProcessBuilder("tesseract", imagePath.toAbsolutePath().toString(), "stdout", "-l", langCode)
                .redirectErrorStream(true)
                .start();
        byte[] output = p.getInputStream().readAllBytes();
        p.waitFor(30, TimeUnit.SECONDS);
        return new String(output, StandardCharsets.UTF_8);
    }

    private void deleteRecursively(Path dir) throws IOException {
        if (!Files.exists(dir)) return;
        try (var walk = Files.walk(dir)) {
            walk.sorted(Comparator.reverseOrder()).forEach(path -> {
                try { Files.deleteIfExists(path); } catch (IOException ignored) {}
            });
        }
    }

    private List<List<Integer>> parseRanges(String rangesSpec, int totalPages) {
        if (rangesSpec == null || rangesSpec.isBlank() || "all".equalsIgnoreCase(rangesSpec.trim())) {
            List<List<Integer>> singlePages = new ArrayList<>();
            for (int p = 1; p <= totalPages; p++) {
                singlePages.add(List.of(p));
            }
            return singlePages;
        }
        List<List<Integer>> groups = new ArrayList<>();
        for (String token : rangesSpec.split(",")) {
            String t = token.trim();
            if (t.isEmpty()) continue;
            if (t.contains("-")) {
                String[] parts = t.split("-", 2);
                int start = Integer.parseInt(parts[0].trim());
                int end = Integer.parseInt(parts[1].trim());
                if (start < 1 || end > totalPages || start > end) {
                    throw ApiException.badRequest("INVALID_RANGE", "Invalid page range: " + t);
                }
                List<Integer> list = new ArrayList<>();
                for (int i = start; i <= end; i++) list.add(i);
                groups.add(list);
            } else {
                int p = Integer.parseInt(t);
                if (p < 1 || p > totalPages) {
                    throw ApiException.badRequest("INVALID_RANGE", "Page out of range: " + p);
                }
                groups.add(List.of(p));
            }
        }
        if (groups.isEmpty()) {
            throw ApiException.badRequest("INVALID_RANGE", "No valid page ranges specified");
        }
        return groups;
    }

    private Set<Integer> allPages(int total) {
        Set<Integer> s = new HashSet<>();
        for (int i = 1; i <= total; i++) s.add(i);
        return s;
    }

    private byte[] buildDocx(List<String> pageTexts) throws IOException {
        ByteArrayOutputStream out = new ByteArrayOutputStream();
        try (ZipOutputStream zos = new ZipOutputStream(out, StandardCharsets.UTF_8)) {
            writeZipEntry(zos, "[Content_Types].xml", """
                    <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
                    <Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">
                      <Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>
                      <Default Extension="xml" ContentType="application/xml"/>
                      <Override PartName="/word/document.xml" ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.document.main+xml"/>
                    </Types>""");
            writeZipEntry(zos, "_rels/.rels", """
                    <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
                    <Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">
                      <Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="word/document.xml"/>
                    </Relationships>""");
            StringBuilder body = new StringBuilder();
            for (int i = 0; i < pageTexts.size(); i++) {
                body.append("<w:p><w:r><w:rPr><w:b/></w:rPr><w:t>Page ").append(i + 1).append("</w:t></w:r></w:p>");
                for (String line : pageTexts.get(i).split("\\R")) {
                    if (!line.isBlank()) {
                        body.append("<w:p><w:r><w:t xml:space=\"preserve\">")
                                .append(xmlEscape(line))
                                .append("</w:t></w:r></w:p>");
                    }
                }
            }
            writeZipEntry(zos, "word/document.xml", """
                    <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
                    <w:document xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main">
                      <w:body>""" + body + "</w:body></w:document>");
        }
        return out.toByteArray();
    }

    private byte[] buildXlsx(List<String> pageTexts) throws IOException {
        ByteArrayOutputStream out = new ByteArrayOutputStream();
        try (ZipOutputStream zos = new ZipOutputStream(out, StandardCharsets.UTF_8)) {
            writeZipEntry(zos, "[Content_Types].xml", """
                    <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
                    <Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">
                      <Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>
                      <Default Extension="xml" ContentType="application/xml"/>
                      <Override PartName="/xl/workbook.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.sheet.main+xml"/>
                      <Override PartName="/xl/worksheets/sheet1.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.worksheet+xml"/>
                    </Types>""");
            writeZipEntry(zos, "_rels/.rels", """
                    <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
                    <Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">
                      <Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="xl/workbook.xml"/>
                    </Relationships>""");
            writeZipEntry(zos, "xl/_rels/workbook.xml.rels", """
                    <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
                    <Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">
                      <Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/worksheet" Target="worksheets/sheet1.xml"/>
                    </Relationships>""");
            writeZipEntry(zos, "xl/workbook.xml", """
                    <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
                    <workbook xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main"
                              xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships">
                      <sheets><sheet name="Extracted PDF" sheetId="1" r:id="rId1"/></sheets>
                    </workbook>""");
            StringBuilder rows = new StringBuilder();
            int rowIdx = 1;
            rows.append("<row r=\"").append(rowIdx++).append("\"><c r=\"A1\" t=\"inlineStr\"><is><t>Page</t></is></c><c r=\"B1\" t=\"inlineStr\"><is><t>Content</t></is></c></row>");
            for (int i = 0; i < pageTexts.size(); i++) {
                for (String line : pageTexts.get(i).split("\\R")) {
                    if (line.isBlank()) continue;
                    rows.append("<row r=\"").append(rowIdx).append("\">")
                            .append("<c r=\"A").append(rowIdx).append("\"><v>").append(i + 1).append("</v></c>")
                            .append("<c r=\"B").append(rowIdx).append("\" t=\"inlineStr\"><is><t>").append(xmlEscape(line)).append("</t></is></c>")
                            .append("</row>");
                    rowIdx++;
                }
            }
            writeZipEntry(zos, "xl/worksheets/sheet1.xml", """
                    <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
                    <worksheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main">
                      <sheetData>""" + rows + "</sheetData></worksheet>");
        }
        return out.toByteArray();
    }

    private byte[] buildPptx(List<String> pageTexts) throws IOException {
        ByteArrayOutputStream out = new ByteArrayOutputStream();
        try (ZipOutputStream zos = new ZipOutputStream(out, StandardCharsets.UTF_8)) {
            StringBuilder overrides = new StringBuilder();
            StringBuilder sldIdLst = new StringBuilder();
            StringBuilder presRels = new StringBuilder();
            int count = Math.max(1, pageTexts.size());
            for (int i = 1; i <= count; i++) {
                overrides.append("<Override PartName=\"/ppt/slides/slide").append(i)
                        .append(".xml\" ContentType=\"application/vnd.openxmlformats-officedocument.presentationml.slide+xml\"/>");
                sldIdLst.append("<p:sldId id=\"").append(255 + i).append("\" r:id=\"rId").append(i).append("\"/>");
                presRels.append("<Relationship Id=\"rId").append(i)
                        .append("\" Type=\"http://schemas.openxmlformats.org/officeDocument/2006/relationships/slide\" Target=\"slides/slide")
                        .append(i).append(".xml\"/>");
            }
            writeZipEntry(zos, "[Content_Types].xml", """
                    <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
                    <Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">
                      <Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>
                      <Default Extension="xml" ContentType="application/xml"/>
                      <Override PartName="/ppt/presentation.xml" ContentType="application/vnd.openxmlformats-officedocument.presentationml.presentation.main+xml"/>
                      """ + overrides + "</Types>");
            writeZipEntry(zos, "_rels/.rels", """
                    <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
                    <Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">
                      <Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="ppt/presentation.xml"/>
                    </Relationships>""");
            writeZipEntry(zos, "ppt/_rels/presentation.xml.rels",
                    "<?xml version=\"1.0\" encoding=\"UTF-8\" standalone=\"yes\"?><Relationships xmlns=\"http://schemas.openxmlformats.org/package/2006/relationships\">"
                            + presRels + "</Relationships>");
            writeZipEntry(zos, "ppt/presentation.xml", """
                    <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
                    <p:presentation xmlns:p="http://schemas.openxmlformats.org/presentationml/2006/main"
                                    xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships">
                      <p:sldIdLst>""" + sldIdLst + "</p:sldIdLst><p:sldSz cx=\"9144000\" cy=\"6858000\"/></p:presentation>");
            for (int i = 0; i < count; i++) {
                String text = i < pageTexts.size() ? pageTexts.get(i) : "";
                writeZipEntry(zos, "ppt/slides/slide" + (i + 1) + ".xml", """
                        <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
                        <p:sld xmlns:p="http://schemas.openxmlformats.org/presentationml/2006/main"
                               xmlns:a="http://schemas.openxmlformats.org/drawingml/2006/main">
                          <p:cSld><p:spTree>
                            <p:nvGrpSpPr><p:cNvPr id="1" name=""/><p:cNvGrpSpPr/><p:nvPr/></p:nvGrpSpPr>
                            <p:grpSpPr/>
                            <p:sp>
                              <p:nvSpPr><p:cNvPr id="2" name="SlideText"/><p:cNvSpPr txBox="1"/><p:nvPr/></p:nvSpPr>
                              <p:spPr><a:xfrm><a:off x="457200" y="457200"/><a:ext cx="8229600" cy="5943600"/></a:xfrm><a:prstGeom prst="rect"><a:avLst/></a:prstGeom></p:spPr>
                              <p:txBody><a:bodyPr/><a:lstStyle/><a:p><a:r><a:t>""" + xmlEscape("Slide " + (i + 1) + "\n" + text) + """
                              </a:t></a:r></a:p></p:txBody>
                            </p:sp>
                          </p:spTree></p:cSld>
                        </p:sld>""");
            }
        }
        return out.toByteArray();
    }

    private void writeZipEntry(ZipOutputStream zos, String name, String content) throws IOException {
        zos.putNextEntry(new ZipEntry(name));
        zos.write(content.getBytes(StandardCharsets.UTF_8));
        zos.closeEntry();
    }

    private String xmlEscape(String s) {
        if (s == null) return "";
        StringBuilder sb = new StringBuilder(s.length());
        for (int i = 0; i < s.length(); i++) {
            char c = s.charAt(i);
            switch (c) {
                case '&' -> sb.append("&amp;");
                case '<' -> sb.append("&lt;");
                case '>' -> sb.append("&gt;");
                case '"' -> sb.append("&quot;");
                case '\'' -> sb.append("&apos;");
                default -> {
                    if (c == 0x9 || c == 0xA || c == 0xD || (c >= 0x20 && c <= 0xD7FF) || (c >= 0xE000 && c <= 0xFFFD)) {
                        sb.append(c);
                    }
                }
            }
        }
        return sb.toString();
    }
}
