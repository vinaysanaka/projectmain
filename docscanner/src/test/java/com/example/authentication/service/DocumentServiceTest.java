package com.example.authentication.service;

import com.example.authentication.dto.DocumentResponse;
import com.example.authentication.entity.Document;
import com.example.authentication.repository.DocumentRepository;
import org.apache.pdfbox.Loader;
import org.apache.pdfbox.pdmodel.PDDocument;
import org.apache.pdfbox.text.PDFTextStripper;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.io.TempDir;
import org.springframework.mock.web.MockMultipartFile;
import org.springframework.web.multipart.MultipartFile;
import org.springframework.web.server.ResponseStatusException;

import javax.imageio.ImageIO;
import java.awt.image.BufferedImage;
import java.io.ByteArrayOutputStream;
import java.nio.file.Files;
import java.nio.file.Path;
import java.nio.charset.StandardCharsets;
import java.util.List;
import java.util.concurrent.atomic.AtomicReference;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

class DocumentServiceTest {

    @TempDir
    Path storageLocation;

    @Test
    void convertsJpegToPdfAndSavesIt() throws Exception {
        DocumentRepository repository = mock(DocumentRepository.class);
        AtomicReference<Document> savedDocument = new AtomicReference<>();
        when(repository.save(any(Document.class))).thenAnswer(invocation -> {
            Document document = invocation.getArgument(0);
            savedDocument.set(document);
            return document;
        });

        ByteArrayOutputStream imageBytes = new ByteArrayOutputStream();
        ImageIO.write(new BufferedImage(8, 8, BufferedImage.TYPE_INT_RGB), "jpg", imageBytes);
        MockMultipartFile upload = new MockMultipartFile(
                "file",
                "sample.jpg",
                "image/jpeg",
                imageBytes.toByteArray()
        );

        DocumentResponse response = new DocumentService(repository, storageLocation)
                .convertAndSave(upload, "reader@example.com");

        assertEquals("sample", response.title());
        assertEquals(1, response.pageCount());
        Path savedPath = Path.of(savedDocument.get().getFilePath());
        assertTrue(Files.isRegularFile(savedPath));
        try (PDDocument pdf = Loader.loadPDF(Files.readAllBytes(savedPath))) {
            assertEquals(1, pdf.getNumberOfPages());
        }
        verify(repository).save(any(Document.class));
    }

    @Test
    void convertsTextToPdfAndSavesOwnerAndPath() throws Exception {
        DocumentRepository repository = mock(DocumentRepository.class);
        AtomicReference<Document> savedDocument = new AtomicReference<>();
        when(repository.save(any(Document.class))).thenAnswer(invocation -> {
            Document document = invocation.getArgument(0);
            savedDocument.set(document);
            return document;
        });
        DocumentService service = new DocumentService(repository, storageLocation);
        String text = String.join("\n", java.util.Collections.nCopies(55, "Document text"));
        MockMultipartFile upload = new MockMultipartFile(
                "file",
                "notes.txt",
                "text/plain",
                text.getBytes(StandardCharsets.UTF_8)
        );

        DocumentResponse response = service.convertAndSave(upload, "reader@example.com");

        assertEquals("notes", response.title());
        assertEquals(2, response.pageCount());
        Document document = savedDocument.get();
        assertEquals("reader@example.com", document.getOwnerEmail());
        assertTrue(Files.isRegularFile(Path.of(document.getFilePath())));
        try (PDDocument pdf = Loader.loadPDF(Files.readAllBytes(Path.of(document.getFilePath())))) {
            assertEquals(2, pdf.getNumberOfPages());
        }
        verify(repository).save(any(Document.class));
    }

    @Test
    void wrapsWideTextToPreventOverflowAndPreservesItsContent() throws Exception {
        DocumentRepository repository = mock(DocumentRepository.class);
        AtomicReference<Document> savedDocument = new AtomicReference<>();
        when(repository.save(any(Document.class))).thenAnswer(invocation -> {
            Document document = invocation.getArgument(0);
            savedDocument.set(document);
            return document;
        });
        String text = "W".repeat(100);
        MockMultipartFile upload = new MockMultipartFile(
                "file",
                "wide.txt",
                "text/plain",
                text.getBytes(StandardCharsets.UTF_8)
        );

        new DocumentService(repository, storageLocation).convertAndSave(upload, "reader@example.com");

        try (PDDocument pdf = Loader.loadPDF(Files.readAllBytes(Path.of(savedDocument.get().getFilePath())))) {
            String extracted = new PDFTextStripper().getText(pdf).strip();
            assertEquals(2, extracted.lines().count());
            assertEquals(text, extracted.replaceAll("\\s", ""));
        }
    }

    @Test
    void convertsAndMergesMultipleFilesInSelectionOrder() throws Exception {
        DocumentRepository repository = mock(DocumentRepository.class);
        AtomicReference<Document> savedDocument = new AtomicReference<>();
        when(repository.save(any(Document.class))).thenAnswer(invocation -> {
            Document document = invocation.getArgument(0);
            savedDocument.set(document);
            return document;
        });

        ByteArrayOutputStream imageBytes = new ByteArrayOutputStream();
        ImageIO.write(new BufferedImage(8, 8, BufferedImage.TYPE_INT_RGB), "jpg", imageBytes);
        List<MultipartFile> uploads = List.of(
                new MockMultipartFile("files", "cover.jpg", "image/jpeg", imageBytes.toByteArray()),
                new MockMultipartFile(
                        "files",
                        "notes.txt",
                        "text/plain",
                        "Merged text page".getBytes(StandardCharsets.UTF_8)
                )
        );

        DocumentResponse response = new DocumentService(repository, storageLocation)
                .convertAndSave(uploads, "reader@example.com");

        assertEquals("cover_combined", response.title());
        assertEquals(2, response.pageCount());
        try (PDDocument pdf = Loader.loadPDF(
                Files.readAllBytes(Path.of(savedDocument.get().getFilePath())))) {
            assertEquals(2, pdf.getNumberOfPages());
            PDFTextStripper stripper = new PDFTextStripper();
            stripper.setStartPage(1);
            stripper.setEndPage(1);
            assertTrue(stripper.getText(pdf).isBlank());
            stripper.setStartPage(2);
            stripper.setEndPage(2);
            assertTrue(stripper.getText(pdf).contains("Merged text page"));
        }
        verify(repository).save(any(Document.class));
    }

    @Test
    void rejectsMoreThanTwentyFilesBeforeConverting() {
        DocumentRepository repository = mock(DocumentRepository.class);
        MockMultipartFile upload = new MockMultipartFile(
                "files",
                "sample.txt",
                "text/plain",
                "text".getBytes(StandardCharsets.UTF_8)
        );

        ResponseStatusException exception = assertThrows(
                ResponseStatusException.class,
                () -> new DocumentService(repository, storageLocation)
                        .convertAndSave(java.util.Collections.nCopies(21, upload), "reader@example.com")
        );

        assertEquals(400, exception.getStatusCode().value());
    }
}
