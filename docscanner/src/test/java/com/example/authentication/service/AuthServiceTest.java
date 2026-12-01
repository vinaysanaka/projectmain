package com.example.authentication.service;

import com.example.authentication.dto.AuthResponse;
import com.example.authentication.dto.LoginRequest;
import com.example.authentication.dto.RegisterRequest;
import com.example.authentication.entity.User;
import com.example.authentication.repository.UserRepository;
import jakarta.validation.Validation;
import jakarta.validation.Validator;
import jakarta.validation.ValidatorFactory;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.ArgumentCaptor;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;
import org.springframework.dao.DataIntegrityViolationException;
import org.springframework.http.HttpStatus;
import org.springframework.security.crypto.bcrypt.BCryptPasswordEncoder;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.web.server.ResponseStatusException;

import java.util.Optional;
import java.util.Set;

import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.verifyNoInteractions;
import static org.mockito.Mockito.when;

@ExtendWith(MockitoExtension.class)
class AuthServiceTest {

    @Mock
    private UserRepository userRepository;

    @Mock
    private JwtService jwtService;

    private PasswordEncoder passwordEncoder;
    private AuthService authService;

    @BeforeEach
    void setUp() {
        passwordEncoder = new BCryptPasswordEncoder();
        authService = new AuthService(userRepository, passwordEncoder, jwtService);
    }

    @Test
    void registrationNormalizesEmailStoresEncodedPasswordWithoutLoggingIn() {
        when(userRepository.existsByEmail("person@example.com")).thenReturn(false);

        RegisterRequest request = new RegisterRequest();
        request.setEmail("  Person@Example.com ");
        request.setPassword("correct-horse");

        AuthResponse response = authService.register(request);

        ArgumentCaptor<User> userCaptor = ArgumentCaptor.forClass(User.class);
        verify(userRepository).save(userCaptor.capture());
        verifyNoInteractions(jwtService);
        assertEquals("person@example.com", userCaptor.getValue().getEmail());
        assertTrue(passwordEncoder.matches("correct-horse", userCaptor.getValue().getPassword()));
        assertNull(response.getToken());
        assertEquals("person@example.com", response.getEmail());
    }

    @Test
    void duplicateEmailThrowsConflictException() {
        when(userRepository.existsByEmail("person@example.com")).thenReturn(true);

        RegisterRequest request = new RegisterRequest();
        request.setEmail("person@example.com");
        request.setPassword("correct-horse");

        ResponseStatusException exception = assertThrows(
                ResponseStatusException.class,
                () -> authService.register(request)
        );
        assertEquals(HttpStatus.CONFLICT, exception.getStatusCode());
    }

    @Test
    void concurrentDuplicateEmailThrowsConflictException() {
        when(userRepository.existsByEmail("person@example.com")).thenReturn(false);
        when(userRepository.save(any(User.class))).thenThrow(new DataIntegrityViolationException("duplicate"));

        RegisterRequest request = new RegisterRequest();
        request.setEmail("person@example.com");
        request.setPassword("correct-horse");

        ResponseStatusException exception = assertThrows(
                ResponseStatusException.class,
                () -> authService.register(request)
        );
        assertEquals(HttpStatus.CONFLICT, exception.getStatusCode());
    }

    @Test
    void registrationRejectsPasswordsOverTheBcryptByteLimit() {
        RegisterRequest request = new RegisterRequest();
        request.setEmail("person@example.com");
        request.setPassword("é".repeat(37));

        try (ValidatorFactory factory = Validation.buildDefaultValidatorFactory()) {
            Validator validator = factory.getValidator();
            Set<?> violations = validator.validate(request);
            assertFalse(violations.isEmpty());
        }
    }

    @Test
    void invalidLoginThrowsUnauthorizedException() {
        User user = new User("person@example.com", passwordEncoder.encode("correct-horse"));
        when(userRepository.findByEmail("person@example.com")).thenReturn(Optional.of(user));

        LoginRequest request = new LoginRequest();
        request.setEmail("person@example.com");
        request.setPassword("wrong-password");

        ResponseStatusException exception = assertThrows(
                ResponseStatusException.class,
                () -> authService.login(request)
        );
        assertEquals(HttpStatus.UNAUTHORIZED, exception.getStatusCode());
    }

    @Test
    void validLoginReturnsAuthResponseWithToken() {
        User user = new User("person@example.com", passwordEncoder.encode("correct-horse"));
        when(userRepository.findByEmail("person@example.com")).thenReturn(Optional.of(user));
        when(jwtService.generateToken("person@example.com")).thenReturn("valid-jwt-token");

        LoginRequest request = new LoginRequest();
        request.setEmail("person@example.com");
        request.setPassword("correct-horse");

        AuthResponse response = authService.login(request);

        assertEquals("valid-jwt-token", response.getToken());
        assertEquals("person@example.com", response.getEmail());
    }
}
