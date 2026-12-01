package com.example.authentication;

import java.net.URI;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.util.UUID;
import java.util.regex.Matcher;
import java.util.regex.Pattern;

import org.junit.jupiter.api.Test;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.test.web.server.LocalServerPort;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertTrue;

@SpringBootTest(webEnvironment = SpringBootTest.WebEnvironment.RANDOM_PORT, properties = {
        "spring.datasource.url=jdbc:h2:mem:authentication-test",
        "spring.datasource.username=sa",
        "spring.datasource.password=",
        "spring.jpa.hibernate.ddl-auto=create-drop",
        "jwt.secret=404E635266556A586E3272357538782F413F4428472B4B6250645367566B5970",
        "jwt.expiration=86400000"
})
class AuthenticationApplicationTests {

    @LocalServerPort
    private int port;

    @Test
    void contextLoads() {
    }

    @Test
    void loginJwtAuthorizesDocumentList() throws Exception {
        HttpClient client = HttpClient.newHttpClient();
        String email = "jwt-" + UUID.randomUUID() + "@example.com";
        String baseUrl = "http://localhost:" + port;
        HttpRequest registerRequest = HttpRequest.newBuilder()
                .uri(URI.create(baseUrl + "/api/auth/register"))
                .header("Content-Type", "application/json")
                .POST(HttpRequest.BodyPublishers.ofString(
                        "{\"email\":\"" + email + "\",\"password\":\"correct-horse\"}"
                ))
                .build();
        HttpResponse<String> registerResponse = client.send(
                registerRequest,
                HttpResponse.BodyHandlers.ofString()
        );
        assertEquals(201, registerResponse.statusCode());

        HttpRequest loginRequest = HttpRequest.newBuilder()
                .uri(URI.create(baseUrl + "/api/auth/login"))
                .header("Content-Type", "application/json")
                .POST(HttpRequest.BodyPublishers.ofString(
                        "{\"email\":\"" + email + "\",\"password\":\"correct-horse\"}"
                ))
                .build();
        HttpResponse<String> loginResponse = client.send(
                loginRequest,
                HttpResponse.BodyHandlers.ofString()
        );
        assertEquals(200, loginResponse.statusCode());

        Matcher tokenMatcher = Pattern.compile("\"token\"\\s*:\\s*\"([^\"]+)\"")
                .matcher(loginResponse.body());
        assertTrue(tokenMatcher.find(), "Login response should include a JWT.");
        String token = tokenMatcher.group(1);

        HttpRequest documentsRequest = HttpRequest.newBuilder()
                .uri(URI.create(baseUrl + "/api/documents"))
                .header("Authorization", "Bearer " + token)
                .GET()
                .build();
        HttpResponse<String> documentsResponse = client.send(
                documentsRequest,
                HttpResponse.BodyHandlers.ofString()
        );
        assertEquals(200, documentsResponse.statusCode());
    }
}
