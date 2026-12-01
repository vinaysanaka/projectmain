
package com.example.authentication.config;

import org.springframework.beans.factory.annotation.Value;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;

import java.nio.file.Files;
import java.nio.file.Path;
import java.nio.file.Paths;

@Configuration
public class StorageConfig {

    @Value("${file.upload-dir:uploads}")
    private String uploadDir;

    @Bean
    public Path fileStorageLocation() {

        try {
            // Convert the upload directory into an absolute path.
            Path storagePath = Paths.get(uploadDir)
                    .toAbsolutePath()
                    .normalize();

            // Create the folder if it does not exist.
            Files.createDirectories(storagePath);

            return storagePath;

        } catch (Exception exception) {

            throw new RuntimeException(
                    "Could not initialize file storage location",
                    exception
            );
        }
    }
}

