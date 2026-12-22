package com.readnext;

import com.readnext.config.PdfSigningProperties;
import com.readnext.dto.ProDtos;
import com.readnext.service.impl.PdfOperationsServiceImpl;
import org.apache.pdfbox.Loader;
import org.apache.pdfbox.pdmodel.PDDocument;
import org.apache.pdfbox.pdmodel.PDPage;
import org.apache.pdfbox.pdmodel.interactive.digitalsignature.PDSignature;
import org.bouncycastle.asn1.x500.X500Name;
import org.bouncycastle.cert.jcajce.JcaX509CertificateConverter;
import org.bouncycastle.cert.jcajce.JcaX509v3CertificateBuilder;
import org.bouncycastle.jce.provider.BouncyCastleProvider;
import org.bouncycastle.operator.ContentSigner;
import org.bouncycastle.operator.jcajce.JcaContentSignerBuilder;
import org.junit.jupiter.api.Test;

import javax.imageio.ImageIO;
import java.awt.Color;
import java.awt.Graphics2D;
import java.awt.image.BufferedImage;
import java.io.ByteArrayOutputStream;
import java.math.BigInteger;
import java.nio.file.Files;
import java.nio.file.Path;
import java.security.KeyPair;
import java.security.KeyPairGenerator;
import java.security.KeyStore;
import java.security.Provider;
import java.security.cert.Certificate;
import java.security.cert.X509Certificate;
import java.time.Instant;
import java.util.Date;

import static org.assertj.core.api.Assertions.assertThat;

class PdfDigitalSignatureServiceTest {
    private static final Provider BOUNCY_CASTLE = new BouncyCastleProvider();
    private static final char[] KEYSTORE_PASSWORD = "test-keystore-password".toCharArray();

    @Test
    void createsVisibleAndCryptographicallyVerifiableSignature() throws Exception {
        Path keyStorePath = Files.createTempFile("readnext-signing-test-", ".p12");
        try {
            createTestKeyStore(keyStorePath);
            PdfOperationsServiceImpl service = new PdfOperationsServiceImpl(
                    new PdfSigningProperties(
                            keyStorePath.toString(),
                            new String(KEYSTORE_PASSWORD),
                            "readnext-test"
                    )
            );

            byte[] signedPdf = service.applyDigitalSignature(
                    createSamplePdf(),
                    "Alice Reader",
                    "Document approval",
                    1,
                    350f,
                    48f,
                    createSignaturePng()
            );

            try (PDDocument document = Loader.loadPDF(signedPdf)) {
                assertThat(document.getSignatureDictionaries()).hasSize(1);
                PDSignature signature = document.getSignatureDictionaries().getFirst();
                assertThat(signature.getName()).isEqualTo("Alice Reader");
                assertThat(signature.getReason()).isEqualTo("Document approval");
            }

            var verification = service.verifyDigitalSignatures(signedPdf);
            assertThat(verification.hasSignatures()).isTrue();
            assertThat(verification.signatures()).singleElement().satisfies(check -> {
                assertThat(check.signerName()).isEqualTo("Alice Reader");
                assertThat(check.signingCertificate()).contains("CN=ReadNext Test Signer");
                assertThat(check.cryptographicallyValid()).isTrue();
            });

            byte[] tamperedPdf = signedPdf.clone();
            int signerNameOffset = indexOf(
                    tamperedPdf,
                    "Alice Reader".getBytes(java.nio.charset.StandardCharsets.US_ASCII)
            );
            assertThat(signerNameOffset).isGreaterThanOrEqualTo(0);
            tamperedPdf[signerNameOffset] = 'X';
            var tamperedVerification = service.verifyDigitalSignatures(tamperedPdf);
            assertThat(tamperedVerification.signatures()).singleElement()
                    .extracting(ProDtos.PdfSignatureCheckDto::cryptographicallyValid)
                    .isEqualTo(false);
        } finally {
            Files.deleteIfExists(keyStorePath);
        }
    }

    private static byte[] createSamplePdf() throws Exception {
        try (PDDocument document = new PDDocument(); ByteArrayOutputStream output = new ByteArrayOutputStream()) {
            document.addPage(new PDPage());
            document.save(output);
            return output.toByteArray();
        }
    }

    private static byte[] createSignaturePng() throws Exception {
        BufferedImage image = new BufferedImage(320, 110, BufferedImage.TYPE_INT_ARGB);
        Graphics2D graphics = image.createGraphics();
        try {
            graphics.setColor(Color.BLACK);
            graphics.drawLine(18, 84, 150, 30);
            graphics.drawLine(150, 30, 278, 76);
        } finally {
            graphics.dispose();
        }
        try (ByteArrayOutputStream output = new ByteArrayOutputStream()) {
            ImageIO.write(image, "png", output);
            return output.toByteArray();
        }
    }

    private static void createTestKeyStore(Path keyStorePath) throws Exception {
        KeyPairGenerator generator = KeyPairGenerator.getInstance("RSA");
        generator.initialize(2048);
        KeyPair keyPair = generator.generateKeyPair();
        Instant now = Instant.now();
        X500Name subject = new X500Name("CN=ReadNext Test Signer");
        ContentSigner certificateSigner = new JcaContentSignerBuilder("SHA256withRSA")
                .setProvider(BOUNCY_CASTLE)
                .build(keyPair.getPrivate());
        X509Certificate certificate = new JcaX509CertificateConverter()
                .setProvider(BOUNCY_CASTLE)
                .getCertificate(new JcaX509v3CertificateBuilder(
                        subject,
                        BigInteger.valueOf(now.toEpochMilli()),
                        Date.from(now.minusSeconds(60)),
                        Date.from(now.plusSeconds(86400)),
                        subject,
                        keyPair.getPublic()
                ).build(certificateSigner));

        KeyStore keyStore = KeyStore.getInstance("PKCS12");
        keyStore.load(null, KEYSTORE_PASSWORD);
        keyStore.setKeyEntry(
                "readnext-test",
                keyPair.getPrivate(),
                KEYSTORE_PASSWORD,
                new Certificate[]{certificate}
        );
        try (var output = Files.newOutputStream(keyStorePath)) {
            keyStore.store(output, KEYSTORE_PASSWORD);
        }
    }

    private static int indexOf(byte[] bytes, byte[] target) {
        outer:
        for (int i = 0; i <= bytes.length - target.length; i++) {
            for (int j = 0; j < target.length; j++) {
                if (bytes[i + j] != target[j]) continue outer;
            }
            return i;
        }
        return -1;
    }
}
