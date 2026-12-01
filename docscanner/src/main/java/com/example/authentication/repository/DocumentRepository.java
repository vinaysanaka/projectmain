package com.example.authentication.repository;

import com.example.authentication.entity.Document;
import org.springframework.data.jpa.repository.JpaRepository;

import java.util.List;
import java.util.Optional;

public interface DocumentRepository extends JpaRepository<Document, Long> {
    List<Document> findByOwnerEmailOrderByCreatedAtDesc(String ownerEmail);

    Optional<Document> findByIdAndOwnerEmail(Long id, String ownerEmail);
}
