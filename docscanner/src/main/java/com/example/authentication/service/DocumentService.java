package com.example.authentication.service;

import com.example.authentication.dto.DocumentResponse;
import com.example.authentication.entity.Document;
import com.example.authentication.repository.DocumentRepository;
import org.apache.pdfbox.Loader;
import org.apache.pdfbox.multipdf.PDFMergerUtility;
import org.apache.pdfbox.pdmodel.PDDocument;
import org.apache.pdfbox.pdmodel.PDPage;
import org.apache.pdfbox.pdmodel.PDPageContentStream;
import org.apache.pdfbox.pdmodel.common.PDRectangle;
import org.apache.pdfbox.pdmodel.font.PDType1Font;
import org.apache.pdfbox.pdmodel.font.Standard14Fonts;
import org.apache.pdfbox.pdmodel.graphics.image.PDImageXObject;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.multipart.MultipartFile;
import org.springframework.web.server.ResponseStatusException;
import java.io.ByteArrayOutputStream;
import java.io.IOException;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Path;
import java.time.LocalDateTime;
import java.util.ArrayList;
import java.util.List;
import java.util.Locale;
import java.util.UUID;

@Service
public class DocumentService {

    private static final int MAX_FILES_PER_CONVERSION = 20;
    private static final float PAGE_MARGIN = 48;
    private static final float FONT_SIZE = 10;
    private static final float LINE_HEIGHT = 14;

    private final DocumentRepository documentRepository;
    private final Path storageLocation;

    public DocumentService(DocumentRepository documentRepository, Path fileStorageLocation) {
        this.documentRepository = documentRepository;
        this.storageLocation = fileStorageLocation;
    }

    @Transactional
    public DocumentResponse convertAndSave(MultipartFile upload, String ownerEmail) {
        return convertAndSave(upload == null ? List.of() : List.of(upload), ownerEmail);
    }

    @Transactional
    public DocumentResponse convertAndSave(List<MultipartFile> uploads, String ownerEmail) {
        if (uploads == null || uploads.isEmpty()) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Choose at least one file.");
        }
        if (uploads.size() > MAX_FILES_PER_CONVERSION) {
            throw new ResponseStatusException(
                    HttpStatus.BAD_REQUEST,
                    "Choose no more than " + MAX_FILES_PER_CONVERSION + " files."
            );
        }

        List<String> originalNames = new ArrayList<>(uploads.size());
        List<Conversion> conversions = new ArrayList<>(uploads.size());
        for (MultipartFile upload : uploads) {
            if (upload == null || upload.isEmpty()) {
                throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Choose non-empty files.");
            }

            String originalName = upload.getOriginalFilename();
            if (originalName == null || originalName.isBlank()) {
                throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "An uploaded file has no name.");
            }

            try {
                conversions.add(convertToPdf(upload, originalName));
            } catch (IOException | IllegalArgumentException exception) {
                throw new ResponseStatusException(
                        HttpStatus.BAD_REQUEST,
                        "The uploaded file '" + originalName + "' could not be converted to PDF.",
                        exception
                );
            }
            originalNames.add(originalName);
        }

        byte[] pdfBytes;
        int pageCount;
        if (conversions.size() == 1) {
            Conversion conversion = conversions.get(0);
            pdfBytes = conversion.bytes();
            pageCount = conversion.pageCount();
        } else {
            try {
                Conversion conversion = mergePdfs(conversions);
                pdfBytes = conversion.bytes();
                pageCount = conversion.pageCount();
            } catch (IOException | IllegalArgumentException exception) {
                throw new ResponseStatusException(
                        HttpStatus.BAD_REQUEST,
                        "The selected files could not be combined into one PDF.",
                        exception
                );
            }
        }

        String title = combinedTitle(originalNames);
        Path destination = storageLocation.resolve(UUID.randomUUID() + ".pdf").normalize();
        if (!destination.startsWith(storageLocation)) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Invalid file name.");
        }

        try {
            Files.write(destination, pdfBytes);
            Document document = documentRepository.save(new Document(
                    title,
                    destination.toString(),
                    ownerEmail,
                    pageCount,
                    pdfBytes.length,
                    LocalDateTime.now()
            ));
            return DocumentResponse.from(document);
        } catch (IOException exception) {
            try {
                Files.deleteIfExists(destination);
            } catch (IOException cleanupException) {
                exception.addSuppressed(cleanupException);
            }
            throw new ResponseStatusException(
                    HttpStatus.INTERNAL_SERVER_ERROR,
                    "Could not save the converted PDF.",
                    exception
            );
        } catch (RuntimeException exception) {
            try {
                Files.deleteIfExists(destination);
            } catch (IOException cleanupException) {
                exception.addSuppressed(cleanupException);
            }
            throw exception;
        }
    }

    private Conversion convertToPdf(MultipartFile upload, String originalName) throws IOException {
        byte[] input = upload.getBytes();
        String extension = extensionOf(originalName);
        if ("pdf".equals(extension)) {
            try (PDDocument pdf = Loader.loadPDF(input);
                 ByteArrayOutputStream output = new ByteArrayOutputStream()) {
                int pageCount = pdf.getNumberOfPages();
                pdf.save(output);
                return new Conversion(output.toByteArray(), pageCount);
            }
        }
        if ("txt".equals(extension)) {
            return textToPdf(input);
        }
        if ("png".equals(extension) || "jpg".equals(extension) || "jpeg".equals(extension)) {
            return imageToPdf(input, originalName);
        }
        throw new ResponseStatusException(
                HttpStatus.BAD_REQUEST,
                "Supported formats are PDF, PNG, JPG, JPEG, and TXT."
        );
    }

    private Conversion mergePdfs(List<Conversion> conversions) throws IOException {
        try (PDDocument merged = new PDDocument();
             ByteArrayOutputStream output = new ByteArrayOutputStream()) {
            PDFMergerUtility merger = new PDFMergerUtility();
            for (Conversion conversion : conversions) {
                try (PDDocument source = Loader.loadPDF(conversion.bytes())) {
                    merger.appendDocument(merged, source);
                }
            }
            int pageCount = merged.getNumberOfPages();
            merged.save(output);
            return new Conversion(output.toByteArray(), pageCount);
        }
    }

    private String combinedTitle(List<String> originalNames) {
        String title = titleOf(originalNames.get(0));
        if (originalNames.size() == 1) {
            return title;
        }
        String suffix = "_combined";
        return title.substring(0, Math.min(title.length(), 120 - suffix.length())) + suffix;
    }

    @Transactional(readOnly = true)
    public List<DocumentResponse> listForOwner(String ownerEmail) {
        return documentRepository.findByOwnerEmailOrderByCreatedAtDesc(ownerEmail)
                .stream()
                .map(DocumentResponse::from)
                .toList();
    }

    @Transactional(readOnly = true)
    public Path getPdfPath(Long id, String ownerEmail) {
        Document document = findOwnedDocument(id, ownerEmail);
        Path path = Path.of(document.getFilePath()).normalize();
        if (!Files.isRegularFile(path)) {
            throw new ResponseStatusException(HttpStatus.NOT_FOUND, "PDF file is missing.");
        }
        return path;
    }

    @Transactional
    public void delete(Long id, String ownerEmail) {
        Document document = findOwnedDocument(id, ownerEmail);
        documentRepository.delete(document);
        try {
            Files.deleteIfExists(Path.of(document.getFilePath()));
        } catch (IOException exception) {
            throw new ResponseStatusException(
                    HttpStatus.INTERNAL_SERVER_ERROR,
                    "Could not delete the PDF file.",
                    exception
            );
        }
    }

    private Document findOwnedDocument(Long id, String ownerEmail) {
        return documentRepository.findByIdAndOwnerEmail(id, ownerEmail)
                .orElseThrow(() -> new ResponseStatusException(HttpStatus.NOT_FOUND, "Document not found."));
    }

    private Conversion imageToPdf(byte[] bytes, String name) throws IOException {
        try (PDDocument pdf = new PDDocument();
             ByteArrayOutputStream output = new ByteArrayOutputStream()) {
            PDPage page = new PDPage(PDRectangle.LETTER);
            pdf.addPage(page);
            PDImageXObject image = PDImageXObject.createFromByteArray(pdf, bytes, name);

            float maxWidth = page.getMediaBox().getWidth() - 2 * PAGE_MARGIN;
            float maxHeight = page.getMediaBox().getHeight() - 2 * PAGE_MARGIN;
            float scale = Math.min(maxWidth / image.getWidth(), maxHeight / image.getHeight());
            float width = image.getWidth() * scale;
            float height = image.getHeight() * scale;
            float x = (page.getMediaBox().getWidth() - width) / 2;
            float y = (page.getMediaBox().getHeight() - height) / 2;

            try (PDPageContentStream content = new PDPageContentStream(pdf, page)) {
                content.drawImage(image, x, y, width, height);
            }
            pdf.save(output);
            return new Conversion(output.toByteArray(), 1);
        }
    }

    private Conversion textToPdf(byte[] bytes) throws IOException {
        String text = new String(bytes, StandardCharsets.UTF_8);
        PDType1Font font = new PDType1Font(Standard14Fonts.FontName.HELVETICA);
        float maxLineWidth = PDRectangle.LETTER.getWidth() - 2 * PAGE_MARGIN;
        List<String> lines = new ArrayList<>();
        for (String line : text.split("\\R", -1)) {
            addWrappedLines(lines, sanitizeText(line), font, maxLineWidth);
        }

        int linesPerPage = (int) ((PDRectangle.LETTER.getHeight() - 2 * PAGE_MARGIN) / LINE_HEIGHT);
        int pageCount = Math.max(1, (lines.size() + linesPerPage - 1) / linesPerPage);
        try (PDDocument pdf = new PDDocument();
             ByteArrayOutputStream output = new ByteArrayOutputStream()) {
            for (int pageIndex = 0; pageIndex < pageCount; pageIndex++) {
                PDPage page = new PDPage(PDRectangle.LETTER);
                pdf.addPage(page);
                try (PDPageContentStream content = new PDPageContentStream(pdf, page)) {
                    content.beginText();
                    content.setFont(font, FONT_SIZE);
                    content.newLineAtOffset(PAGE_MARGIN, page.getMediaBox().getHeight() - PAGE_MARGIN);
                    int start = pageIndex * linesPerPage;
                    int end = Math.min(lines.size(), start + linesPerPage);
                    for (int lineIndex = start; lineIndex < end; lineIndex++) {
                        if (lineIndex > start) {
                            content.newLineAtOffset(0, -LINE_HEIGHT);
                        }
                        content.showText(lines.get(lineIndex));
                    }
                    content.endText();
                }
            }
            pdf.save(output);
            return new Conversion(output.toByteArray(), pageCount);
        }
    }

    private void addWrappedLines(List<String> lines, String source, PDType1Font font, float maxLineWidth)
            throws IOException {
        if (source.isEmpty()) {
            lines.add("");
            return;
        }

        int start = 0;
        while (start < source.length()) {
            int cursor = start;
            int lastSpace = -1;
            float lineWidth = 0;

            while (cursor < source.length()) {
                int codePoint = source.codePointAt(cursor);
                float characterWidth = font.getStringWidth(Character.toString(codePoint)) * FONT_SIZE / 1000;
                if (lineWidth + characterWidth > maxLineWidth && cursor > start) {
                    break;
                }
                lineWidth += characterWidth;
                if (Character.isWhitespace(codePoint)) {
                    lastSpace = cursor;
                }
                cursor += Character.charCount(codePoint);
            }

            if (cursor < source.length() && lastSpace > start) {
                cursor = lastSpace;
            }
            if (cursor == start) {
                cursor += Character.charCount(source.codePointAt(cursor));
            }

            lines.add(source.substring(start, cursor).stripTrailing());
            start = cursor;
            while (start < source.length() && Character.isWhitespace(source.charAt(start))) {
                start++;
            }
        }
    }

    private String sanitizeText(String text) {
        StringBuilder safe = new StringBuilder(text.length());
        text.codePoints().forEach(codePoint -> {
            if ((codePoint >= 32 && codePoint <= 126) || (codePoint >= 160 && codePoint <= 255)) {
                safe.appendCodePoint(codePoint);
            } else {
                safe.append('?');
            }
        });
        return safe.toString();
    }

    private String extensionOf(String name) {
        int dot = name.lastIndexOf('.');
        return dot < 0 ? "" : name.substring(dot + 1).toLowerCase(Locale.ROOT);
    }

    private String titleOf(String originalName) {
        int separator = Math.max(originalName.lastIndexOf('/'), originalName.lastIndexOf('\\'));
        String name = separator >= 0 ? originalName.substring(separator + 1) : originalName;
        int dot = name.lastIndexOf('.');
        String title = dot > 0 ? name.substring(0, dot) : name;
        title = title.replaceAll("[^\\p{L}\\p{N}._ -]", "_").strip();
        if (title.isEmpty()) {
            return "document";
        }
        return title.substring(0, Math.min(title.length(), 120));
    }

    private record Conversion(byte[] bytes, int pageCount) {
    }
}
