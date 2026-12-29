package com.readnext.service.impl;

import com.readnext.dto.ProDtos;
import com.readnext.exception.ApiException;
import com.readnext.config.PdfSigningProperties;
import com.readnext.service.PdfOperationsService;
import org.apache.pdfbox.pdmodel.interactive.digitalsignature.ExternalSigningSupport;
import org.apache.pdfbox.pdmodel.interactive.digitalsignature.PDSignature;
import org.apache.pdfbox.pdmodel.interactive.digitalsignature.SignatureOptions;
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
import org.springframework.http.HttpStatus;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.bouncycastle.cert.X509CertificateHolder;
import org.bouncycastle.cert.jcajce.JcaX509CertificateConverter;
import org.bouncycastle.asn1.ASN1InputStream;
import org.bouncycastle.asn1.ASN1Primitive;
import org.bouncycastle.cms.CMSProcessableByteArray;
import org.bouncycastle.cms.CMSSignedData;
import org.bouncycastle.cms.CMSSignedDataGenerator;
import org.bouncycastle.cms.jcajce.JcaSignerInfoGeneratorBuilder;
import org.bouncycastle.cms.jcajce.JcaSimpleSignerInfoVerifierBuilder;
import org.bouncycastle.cms.SignerInformation;
import org.bouncycastle.cms.SignerInformationStore;
import org.bouncycastle.jce.provider.BouncyCastleProvider;
import org.bouncycastle.operator.ContentSigner;
import org.bouncycastle.operator.DigestCalculatorProvider;
import org.bouncycastle.operator.jcajce.JcaContentSignerBuilder;
import org.bouncycastle.operator.jcajce.JcaDigestCalculatorProviderBuilder;
import org.bouncycastle.cert.jcajce.JcaCertStore;

import javax.imageio.ImageIO;
import java.awt.Color;
import java.awt.image.BufferedImage;
import java.io.ByteArrayInputStream;
import java.io.ByteArrayOutputStream;
import java.io.IOException;
import java.io.InputStream;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Path;
import java.security.GeneralSecurityException;
import java.security.Key;
import java.security.KeyStore;
import java.security.PrivateKey;
import java.security.Provider;
import java.time.Instant;
import java.util.Calendar;
import java.util.Collection;
import java.util.*;
import java.util.concurrent.TimeUnit;
import java.util.zip.ZipEntry;
import java.util.zip.ZipOutputStream;
import java.security.cert.Certificate;
import java.security.cert.X509Certificate;
import org.bouncycastle.operator.OperatorCreationException;
import org.bouncycastle.cms.CMSException;
import org.bouncycastle.util.Store;

@Service
public class PdfOperationsServiceImpl implements PdfOperationsService {
    private static final Logger logger = LoggerFactory.getLogger(PdfOperationsServiceImpl.class);
    private static final Provider BOUNCY_CASTLE = new BouncyCastleProvider();

    private final PdfSigningProperties pdfSigningProperties;

    public PdfOperationsServiceImpl(PdfSigningProperties pdfSigningProperties) {
        this.pdfSigningProperties = pdfSigningProperties;
    }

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
        if (pdfBytes == null || pdfBytes.length == 0) {
            throw ApiException.badRequest("EMPTY_PDF", "PDF file is empty");
        }
        if ((ownerPassword == null || ownerPassword.isBlank()) && (userPassword == null || userPassword.isBlank())) {
            throw ApiException.badRequest("PASSWORD_REQUIRED", "At least a user or owner password is required");
        }
        try (PDDocument doc = Loader.loadPDF(pdfBytes); ByteArrayOutputStream out = new ByteArrayOutputStream()) {
            if (doc.isEncrypted()) {
                throw ApiException.badRequest("ALREADY_ENCRYPTED", "This PDF is already encrypted. Unlock it before changing security settings.");
            }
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
        } catch (ApiException e) {
            throw e;
        } catch (Exception e) {
            throw ApiException.badRequest("PROTECT_FAILED", "Failed to protect PDF: " + e.getMessage());
        }
    }

    @Override
    public byte[] unlock(byte[] pdfBytes, String password) {
        if (pdfBytes == null || pdfBytes.length == 0) {
            throw ApiException.badRequest("EMPTY_PDF", "PDF file is empty");
        }
        if (password == null || password.isBlank()) {
            throw ApiException.badRequest("PASSWORD_REQUIRED", "Password is required to unlock the PDF");
        }
        try (PDDocument doc = Loader.loadPDF(pdfBytes, password);
             ByteArrayOutputStream out = new ByteArrayOutputStream()) {
            if (!doc.isEncrypted()) {
                throw ApiException.badRequest("NOT_ENCRYPTED", "This PDF is not password protected");
            }
            // If opened with an empty user password (permission-only protection),
            // verify owner permission before removing restrictions.
            AccessPermission currentPerm = doc.getCurrentAccessPermission();
            if (currentPerm != null && !currentPerm.isOwnerPermission()) {
                try (PDDocument noPwdProbe = Loader.loadPDF(pdfBytes, "")) {
                    if (noPwdProbe.isEncrypted()) {
                        throw ApiException.badRequest(
                                "OWNER_PASSWORD_REQUIRED",
                                "Owner password is required to remove permission restrictions from this PDF"
                        );
                    }
                } catch (ApiException ae) {
                    throw ae;
                } catch (Exception ignored) {
                    // User password was required to open the PDF, so supplying the user password succeeded.
                }
            }
            doc.setAllSecurityToBeRemoved(true);
            doc.save(out);
            return out.toByteArray();
        } catch (ApiException e) {
            throw e;
        } catch (Exception e) {
            throw ApiException.badRequest("UNLOCK_FAILED", "Invalid password or unable to decrypt PDF: " + e.getMessage());
        }
    }

    @Override
    public byte[] applyDigitalSignature(
            byte[] pdfBytes,
            String signerName,
            String reason,
            int pageNumber,
            float x,
            float y,
            byte[] signaturePngBytes
    ) {
        if (signerName == null || signerName.isBlank()) {
            throw ApiException.badRequest("SIGNER_REQUIRED", "Signer name is required");
        }
        SigningMaterial signingMaterial = loadSigningMaterial();
        byte[] stampedPdf;
        try (PDDocument doc = Loader.loadPDF(pdfBytes); ByteArrayOutputStream out = new ByteArrayOutputStream()) {
            if (pageNumber < 1 || pageNumber > doc.getNumberOfPages()) {
                throw ApiException.badRequest("INVALID_PAGE", "Signature page is outside the PDF page range");
            }
            PDPage page = doc.getPage(pageNumber - 1);
            PDRectangle box = page.getMediaBox();
            float stampWidth = Math.min(195f, box.getWidth() - 24f);
            float stampHeight = signaturePngBytes == null ? 54f : 86f;
            if (stampWidth <= 0 || box.getHeight() < stampHeight + 24f) {
                throw ApiException.badRequest("PAGE_TOO_SMALL", "The selected page is too small for a signature stamp");
            }
            float drawX = Math.max(12f, Math.min(box.getWidth() - stampWidth - 12f, x > 0 ? x : box.getWidth() - stampWidth - 24f));
            float drawY = Math.max(12f, Math.min(box.getHeight() - stampHeight - 12f, y > 0 ? y : 48f));

            PDType1Font bold = new PDType1Font(Standard14Fonts.FontName.HELVETICA_BOLD);
            PDType1Font regular = new PDType1Font(Standard14Fonts.FontName.HELVETICA);
            try (PDPageContentStream cs = new PDPageContentStream(doc, page, PDPageContentStream.AppendMode.APPEND, true, true)) {
                cs.setStrokingColor(new Color(29, 78, 216));
                cs.setNonStrokingColor(new Color(239, 246, 255));
                cs.addRect(drawX, drawY, stampWidth, stampHeight);
                cs.fillAndStroke();

                if (signaturePngBytes != null) {
                    BufferedImage signatureImage = ImageIO.read(new ByteArrayInputStream(signaturePngBytes));
                    if (signatureImage == null) {
                        throw ApiException.badRequest("INVALID_SIGNATURE_IMAGE", "The signature image is not a valid PNG");
                    }
                    PDImageXObject signature = LosslessFactory.createFromImage(doc, signatureImage);
                    cs.drawImage(signature, drawX + 8f, drawY + stampHeight - 34f, stampWidth - 16f, 25f);
                }

                cs.setNonStrokingColor(new Color(15, 23, 42));
                cs.beginText();
                cs.setFont(bold, 10f);
                cs.newLineAtOffset(drawX + 8f, drawY + (signaturePngBytes == null ? 38f : 43f));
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
                cs.showText("Timestamp: " + Instant.now());
                cs.endText();
            }
            doc.getDocumentInformation().setCustomMetadataValue("ReadNext-Signed-By", signerName);
            doc.getDocumentInformation().setCustomMetadataValue("ReadNext-Signed-At", Instant.now().toString());
            doc.save(out);
            stampedPdf = out.toByteArray();
        } catch (ApiException exception) {
            throw exception;
        } catch (Exception exception) {
            throw ApiException.badRequest("SIGN_STAMP_FAILED", "Unable to prepare the visible signature stamp");
        }
        return signIncrementally(stampedPdf, signerName, reason, signingMaterial);
    }

    @Override
    public ProDtos.PdfSignatureVerificationDto verifyDigitalSignatures(byte[] pdfBytes) {
        try (PDDocument doc = Loader.loadPDF(pdfBytes)) {
            List<ProDtos.PdfSignatureCheckDto> checks = new ArrayList<>();
            for (PDSignature signature : doc.getSignatureDictionaries()) {
                boolean valid = false;
                String certificateSubject = null;
                try {
                    byte[] signedContent = signature.getSignedContent(pdfBytes);
                    byte[] contents = extractCmsSignature(signature.getContents(pdfBytes));
                    CMSSignedData signedData = new CMSSignedData(
                            new CMSProcessableByteArray(signedContent),
                            contents
                    );
                    SignerInformationStore signers = signedData.getSignerInfos();
                    Collection<SignerInformation> signerInfos = signers.getSigners();
                    Store<X509CertificateHolder> certificates = signedData.getCertificates();
                    for (SignerInformation signer : signerInfos) {
                        Collection<X509CertificateHolder> matchingCertificates = certificates.getMatches(signer.getSID());
                        for (X509CertificateHolder holder : matchingCertificates) {
                            X509Certificate certificate = new JcaX509CertificateConverter()
                                    .setProvider(BOUNCY_CASTLE)
                                    .getCertificate(holder);
                            certificateSubject = certificate.getSubjectX500Principal().getName();
                            valid = signer.verify(new JcaSimpleSignerInfoVerifierBuilder()
                                    .setProvider(BOUNCY_CASTLE)
                                    .build(certificate));
                            if (valid) break;
                        }
                        if (valid) break;
                    }
                } catch (Exception exception) {
                    logger.warn("Unable to validate an embedded PDF signature", exception);
                }
                checks.add(new ProDtos.PdfSignatureCheckDto(
                        signature.getName(),
                        signature.getReason(),
                        certificateSubject,
                        valid
                ));
            }
            return new ProDtos.PdfSignatureVerificationDto(!checks.isEmpty(), checks);
        } catch (IOException exception) {
            throw ApiException.badRequest("VERIFY_FAILED", "Unable to read PDF signature information");
        }
    }

    private SigningMaterial loadSigningMaterial() {
        String path = pdfSigningProperties.keystorePath();
        String alias = pdfSigningProperties.keyAlias();
        String configuredPassword = pdfSigningProperties.keystorePassword();
        if (path == null || path.isBlank() || alias == null || alias.isBlank()
                || configuredPassword == null || configuredPassword.isEmpty()) {
            throw new ApiException(
                    HttpStatus.SERVICE_UNAVAILABLE,
                    "SIGNING_NOT_CONFIGURED",
                    "Certificate-based PDF signing is not configured on this backend"
            );
        }

        char[] password = configuredPassword.toCharArray();
        try (InputStream input = Files.newInputStream(Path.of(path))) {
            KeyStore keyStore = KeyStore.getInstance("PKCS12");
            keyStore.load(input, password);
            Key key = keyStore.getKey(alias, password);
            if (!(key instanceof PrivateKey privateKey)) {
                throw new GeneralSecurityException("Configured alias does not contain a private key");
            }
            Certificate[] chain = keyStore.getCertificateChain(alias);
            if (chain == null || chain.length == 0) {
                Certificate certificate = keyStore.getCertificate(alias);
                if (certificate == null) {
                    throw new GeneralSecurityException("Configured alias has no certificate");
                }
                chain = new Certificate[]{certificate};
            }
            List<X509Certificate> certificates = new ArrayList<>();
            for (Certificate certificate : chain) {
                if (!(certificate instanceof X509Certificate x509Certificate)) {
                    throw new GeneralSecurityException("Configured certificate chain is not X.509");
                }
                certificates.add(x509Certificate);
            }
            return new SigningMaterial(privateKey, certificates);
        } catch (IOException | GeneralSecurityException exception) {
            logger.error("Unable to load the configured server PDF signing keystore", exception);
            throw new ApiException(
                    HttpStatus.SERVICE_UNAVAILABLE,
                    "SIGNING_CONFIGURATION_INVALID",
                    "The configured server certificate is unavailable for PDF signing"
            );
        } finally {
            Arrays.fill(password, '\0');
        }
    }

    private byte[] signIncrementally(
            byte[] pdfBytes,
            String signerName,
            String reason,
            SigningMaterial signingMaterial
    ) {
        try (PDDocument doc = Loader.loadPDF(pdfBytes);
             ByteArrayOutputStream out = new ByteArrayOutputStream();
             SignatureOptions options = new SignatureOptions()) {
            PDSignature signature = new PDSignature();
            signature.setFilter(PDSignature.FILTER_ADOBE_PPKLITE);
            signature.setSubFilter(PDSignature.SUBFILTER_ADBE_PKCS7_DETACHED);
            signature.setName(signerName);
            signature.setReason(reason == null || reason.isBlank() ? "Approved" : reason);
            signature.setSignDate(Calendar.getInstance());
            options.setPreferredSignatureSize(32768);
            doc.addSignature(signature, options);
            ExternalSigningSupport externalSigning = doc.saveIncrementalForExternalSigning(out);
            byte[] cmsSignature = createDetachedCms(externalSigning.getContent(), signingMaterial);
            externalSigning.setSignature(cmsSignature);
            return out.toByteArray();
        } catch (Exception exception) {
            logger.error("Unable to create the cryptographic PDF signature", exception);
            throw new ApiException(
                    HttpStatus.SERVICE_UNAVAILABLE,
                    "SIGNING_FAILED",
                    "Unable to create a cryptographic signature with the configured server certificate"
            );
        }
    }

    private byte[] createDetachedCms(InputStream content, SigningMaterial signingMaterial)
            throws IOException, GeneralSecurityException, OperatorCreationException, CMSException {
        String algorithm = switch (signingMaterial.privateKey().getAlgorithm().toUpperCase(Locale.ROOT)) {
            case "RSA" -> "SHA256withRSA";
            case "EC", "ECDSA" -> "SHA256withECDSA";
            default -> throw new GeneralSecurityException("Unsupported server signing key algorithm");
        };
        ContentSigner contentSigner = new JcaContentSignerBuilder(algorithm)
                .setProvider(BOUNCY_CASTLE)
                .build(signingMaterial.privateKey());
        DigestCalculatorProvider digestCalculatorProvider = new JcaDigestCalculatorProviderBuilder()
                .setProvider(BOUNCY_CASTLE)
                .build();
        CMSSignedDataGenerator generator = new CMSSignedDataGenerator();
        generator.addSignerInfoGenerator(new JcaSignerInfoGeneratorBuilder(digestCalculatorProvider)
                .build(contentSigner, signingMaterial.certificates().getFirst()));
        generator.addCertificates(new JcaCertStore(signingMaterial.certificates()));
        CMSSignedData signedData = generator.generate(
                new CMSProcessableByteArray(content.readAllBytes()),
                false
        );
        return signedData.getEncoded();
    }

    private byte[] extractCmsSignature(byte[] paddedContents) throws IOException {
        try (ASN1InputStream input = new ASN1InputStream(paddedContents)) {
            ASN1Primitive signedData = input.readObject();
            if (signedData == null) {
                throw new IOException("PDF signature content is empty");
            }
            return signedData.getEncoded();
        }
    }

    private record SigningMaterial(PrivateKey privateKey, List<X509Certificate> certificates) {
    }

    @Override
    public ProDtos.OcrResultDto runOcr(byte[] fileBytes, String language) {
        String requestedLanguage = language == null || language.isBlank() ? "eng" : language.toLowerCase(Locale.ROOT);
        String langCode = switch (requestedLanguage) {
            case "hindi", "hin", "hi" -> "hin";
            case "marathi", "mar", "mr" -> "mar";
            case "all", "eng+hin+mar" -> "eng+hin+mar";
            case "english", "eng", "en" -> "eng";
            default -> throw ApiException.badRequest(
                    "UNSUPPORTED_OCR_LANGUAGE",
                    "OCR language must be English (eng), Hindi (hin), Marathi (mar), or eng+hin+mar"
            );
        };
        if (isTesseractAvailable()) {
            Path tempDir;
            try {
                tempDir = Files.createTempDirectory("readnext-ocr-");
            } catch (IOException exception) {
                throw new ApiException(
                        HttpStatus.SERVICE_UNAVAILABLE,
                        "OCR_STORAGE_UNAVAILABLE",
                        "Unable to prepare temporary storage for OCR"
                );
            }
            try {
                Path inputPath = tempDir.resolve("input.bin");
                StringBuilder combined = new StringBuilder();
                boolean isPdf = fileBytes.length >= 4 && fileBytes[0] == '%' && fileBytes[1] == 'P';
                int pageCount = 0;
                if (isPdf) {
                    try (PDDocument doc = Loader.loadPDF(fileBytes)) {
                        PDFRenderer renderer = new PDFRenderer(doc);
                        pageCount = doc.getNumberOfPages();
                        int pagesToProcess = Math.min(pageCount, 20);
                        for (int i = 0; i < pagesToProcess; i++) {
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
                String note = "OCR completed via Tesseract (" + langCode + ")";
                if (pageCount > 20) {
                    note += "; only the first 20 pages were processed";
                }
                return new ProDtos.OcrResultDto(
                        langCode, true, "Tesseract OCR", combined.toString().trim(), note);
            } catch (IOException exception) {
                throw new ApiException(
                        HttpStatus.SERVICE_UNAVAILABLE,
                        "OCR_FAILED",
                        "Tesseract OCR failed: " + exception.getMessage()
                );
            } catch (InterruptedException exception) {
                Thread.currentThread().interrupt();
                throw new ApiException(
                        HttpStatus.SERVICE_UNAVAILABLE,
                        "OCR_INTERRUPTED",
                        "Tesseract OCR was interrupted"
                );
            } finally {
                try {
                    deleteRecursively(tempDir);
                } catch (IOException exception) {
                    logger.warn("Unable to remove temporary OCR files", exception);
                }
            }
        }

        String embedded = "";
        if (fileBytes.length >= 4 && fileBytes[0] == '%' && fileBytes[1] == 'P') {
            embedded = extractText(fileBytes);
        }
        String note = "Tesseract OCR is unavailable on the server for language " + langCode + ". " +
                (embedded.isBlank()
                        ? "No embedded text stream was found in this scanned file."
                        : "Returned embedded PDF text stream as fallback.");
        return new ProDtos.OcrResultDto(langCode, false, "Embedded PDF Fallback", embedded, note);
    }

    private boolean isTesseractAvailable() {
        try {
            Process check = new ProcessBuilder("tesseract", "--version")
                    .redirectOutput(ProcessBuilder.Redirect.DISCARD)
                    .redirectError(ProcessBuilder.Redirect.DISCARD)
                    .start();
            if (!check.waitFor(5, TimeUnit.SECONDS)) {
                check.destroyForcibly();
                return false;
            }
            return check.exitValue() == 0;
        } catch (IOException exception) {
            return false;
        } catch (InterruptedException exception) {
            Thread.currentThread().interrupt();
            throw new ApiException(
                    HttpStatus.SERVICE_UNAVAILABLE,
                    "OCR_INTERRUPTED",
                    "OCR availability check was interrupted"
            );
        }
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
            Set<String> requestedNames = new HashSet<>();
            if (fields != null) {
                for (Map<String, Object> f : fields) {
                    if (f == null) {
                        throw ApiException.badRequest("INVALID_FORM_FIELD", "Form field definition cannot be empty");
                    }
                    Object rawName = f.get("name");
                    String name = rawName instanceof String value ? value.trim() : "";
                    if (!name.matches("[A-Za-z_][A-Za-z0-9_.-]{0,119}")) {
                        throw ApiException.badRequest("INVALID_FORM_FIELD", "Form field names must use letters, numbers, underscores, dots, or hyphens");
                    }
                    if (!requestedNames.add(name)) {
                        throw ApiException.badRequest("DUPLICATE_FORM_FIELD", "Form field names must be unique");
                    }

                    PDField existingField = acroForm.getField(name);
                    PDField field;
                    if (existingField != null) {
                        field = existingField;
                    } else {
                        if (doc.getNumberOfPages() == 0) {
                            throw ApiException.badRequest("EMPTY_PDF", "A form field cannot be added to a PDF without pages");
                        }
                        int pageNum = integerField(f, "page", 1);
                        if (pageNum < 1 || pageNum > doc.getNumberOfPages()) {
                            throw ApiException.badRequest("INVALID_FORM_FIELD", "Form field page is outside the PDF page range");
                        }
                        PDPage page = doc.getPage(pageNum - 1);
                        PDRectangle pageBounds = page.getMediaBox();
                        boolean normalizedBounds = f.containsKey("xRatio")
                                || f.containsKey("yTopRatio")
                                || f.containsKey("wRatio")
                                || f.containsKey("hRatio");
                        float x;
                        float y;
                        float width;
                        float height;
                        if (normalizedBounds) {
                            float xRatio = floatField(f, "xRatio", 0);
                            float yTopRatio = floatField(f, "yTopRatio", 0);
                            float wRatio = floatField(f, "wRatio", 0);
                            float hRatio = floatField(f, "hRatio", 0);
                            if (xRatio < 0 || yTopRatio < 0 || wRatio <= 0 || hRatio <= 0
                                    || xRatio + wRatio > 1 || yTopRatio + hRatio > 1) {
                                throw ApiException.badRequest("INVALID_FORM_FIELD", "Normalized form field bounds must fit inside the selected PDF page");
                            }
                            width = wRatio * pageBounds.getWidth();
                            height = hRatio * pageBounds.getHeight();
                            x = pageBounds.getLowerLeftX() + xRatio * pageBounds.getWidth();
                            y = pageBounds.getLowerLeftY()
                                    + (1 - yTopRatio - hRatio) * pageBounds.getHeight();
                        } else {
                            x = floatField(f, "x", 72);
                            y = floatField(f, "y", 650);
                            width = floatField(f, "w", 220);
                            height = floatField(f, "h", 24);
                        }
                        if (width <= 0 || height <= 0
                                || x < pageBounds.getLowerLeftX()
                                || y < pageBounds.getLowerLeftY()
                                || x + width > pageBounds.getUpperRightX()
                                || y + height > pageBounds.getUpperRightY()) {
                            throw ApiException.badRequest("INVALID_FORM_FIELD", "Form field bounds must fit inside the selected PDF page");
                        }

                        PDTextField textField = new PDTextField(acroForm);
                        textField.setPartialName(name);
                        PDAnnotationWidget widget = textField.getWidgets().get(0);
                        widget.setRectangle(new PDRectangle(x, y, width, height));
                        widget.setPage(page);
                        page.getAnnotations().add(widget);
                        acroForm.getFields().add(textField);
                        field = textField;
                    }

                    Object rawLabel = f.get("label");
                    if (rawLabel instanceof String label && !label.isBlank()) {
                        field.setAlternateFieldName(label.trim());
                    }
                    if (f.containsKey("required")) {
                        field.setRequired(Boolean.TRUE.equals(f.get("required")));
                    }
                    if (f.containsKey("value") && f.get("value") != null) {
                        field.setValue(String.valueOf(f.get("value")));
                    }
                }
            }
            if (values != null) {
                if (!values.isEmpty()) {
                    for (PDField field : acroForm.getFieldTree()) {
                        String name = field.getFullyQualifiedName();
                        String value = values.get(name);
                        if (field.isRequired() && (value == null || value.isBlank())) {
                            throw ApiException.badRequest(
                                    "REQUIRED_FORM_FIELD",
                                    "Required form field " + name + " cannot be empty"
                            );
                        }
                    }
                }
                for (Map.Entry<String, String> entry : values.entrySet()) {
                    PDField field = acroForm.getField(entry.getKey());
                    if (field == null) {
                        throw ApiException.badRequest("UNKNOWN_FORM_FIELD", "No PDF form field exists with name " + entry.getKey());
                    }
                    if (field.isRequired() && (entry.getValue() == null || entry.getValue().isBlank())) {
                        throw ApiException.badRequest("REQUIRED_FORM_FIELD", "Required form field " + entry.getKey() + " cannot be empty");
                    }
                    if (entry.getValue() != null) {
                        field.setValue(entry.getValue());
                    }
                }
            }
            acroForm.refreshAppearances();
            doc.save(out);
            return out.toByteArray();
        } catch (ApiException exception) {
            throw exception;
        } catch (Exception e) {
            throw ApiException.badRequest("FORM_FAILED", "Failed to process PDF form: " + e.getMessage());
        }
    }

    private int integerField(Map<String, Object> field, String name, int defaultValue) {
        Object value = field.get(name);
        if (value == null) return defaultValue;
        if (value instanceof Number number) return number.intValue();
        throw ApiException.badRequest("INVALID_FORM_FIELD", "Form field " + name + " must be a number");
    }

    private float floatField(Map<String, Object> field, String name, float defaultValue) {
        Object value = field.get(name);
        if (value == null) return defaultValue;
        if (value instanceof Number number) {
            float parsed = number.floatValue();
            if (Float.isFinite(parsed)) return parsed;
        }
        throw ApiException.badRequest("INVALID_FORM_FIELD", "Form field " + name + " must be a finite number");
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
        Path outputPath = imagePath.resolveSibling(imagePath.getFileName() + ".output");
        Process process = new ProcessBuilder(
                "tesseract", imagePath.toAbsolutePath().toString(), "stdout", "-l", langCode)
                .redirectErrorStream(true)
                .redirectOutput(outputPath.toFile())
                .start();
        try {
            if (!process.waitFor(30, TimeUnit.SECONDS)) {
                process.destroyForcibly();
                process.waitFor();
                throw new IOException("Tesseract exceeded the 30-second execution limit");
            }
            String output = Files.readString(outputPath, StandardCharsets.UTF_8);
            if (process.exitValue() != 0) {
                throw new IOException("Tesseract exited with status " + process.exitValue() + ": " + output.trim());
            }
            return output;
        } finally {
            Files.deleteIfExists(outputPath);
        }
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
        if (totalPages < 1) {
            throw ApiException.badRequest("EMPTY_PDF", "The PDF contains no pages");
        }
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
