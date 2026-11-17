package com.example.authentication;

import com.example.authentication.controller.AuthController;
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

import java.util.Optional;
import java.util.Set;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

@ExtendWith(MockitoExtension.class)
class AuthControllerTest {

    @Mock
    private UserRepository userRepository;

    private PasswordEncoder passwordEncoder;
    private AuthController controller;

    @BeforeEach
    void setUp() {
        passwordEncoder = new BCryptPasswordEncoder();
        controller = new AuthController(userRepository, passwordEncoder);
    }

    @Test
    void registrationNormalizesEmailAndStoresAnEncodedPassword() {
        when(userRepository.existsByEmail("person@example.com")).thenReturn(false);
        RegisterRequest request = new RegisterRequest();
        request.setEmail("  Person@Example.com ");
        request.setPassword("correct-horse");

        var response = controller.registerUser(request);

        ArgumentCaptor<User> userCaptor = ArgumentCaptor.forClass(User.class);
        verify(userRepository).save(userCaptor.capture());
        assertEquals(HttpStatus.CREATED, response.getStatusCode());
        assertEquals("person@example.com", userCaptor.getValue().getEmail());
        assertTrue(passwordEncoder.matches("correct-horse", userCaptor.getValue().getPassword()));
    }

    @Test
    void duplicateEmailReturnsConflict() {
        when(userRepository.existsByEmail("person@example.com")).thenReturn(true);
        RegisterRequest request = new RegisterRequest();
        request.setEmail("person@example.com");
        request.setPassword("correct-horse");

        var response = controller.registerUser(request);

        assertEquals(HttpStatus.CONFLICT, response.getStatusCode());
    }

    @Test
    void concurrentDuplicateEmailReturnsConflict() {
        when(userRepository.existsByEmail("person@example.com")).thenReturn(false);
        when(userRepository.save(any(User.class))).thenThrow(new DataIntegrityViolationException("duplicate"));
        RegisterRequest request = new RegisterRequest();
        request.setEmail("person@example.com");
        request.setPassword("correct-horse");

        var response = controller.registerUser(request);

        assertEquals(HttpStatus.CONFLICT, response.getStatusCode());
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
    void invalidLoginReturnsUnauthorized() {
        User user = new User("person@example.com", passwordEncoder.encode("correct-horse"));
        when(userRepository.findByEmail("person@example.com")).thenReturn(Optional.of(user));
        LoginRequest request = new LoginRequest();
        request.setEmail("person@example.com");
        request.setPassword("wrong-password");

        var response = controller.loginUser(request);

        assertEquals(HttpStatus.UNAUTHORIZED, response.getStatusCode());
    }

    @Test
    void validLoginReturnsOk() {
        User user = new User("person@example.com", passwordEncoder.encode("correct-horse"));
        when(userRepository.findByEmail("person@example.com")).thenReturn(Optional.of(user));
        LoginRequest request = new LoginRequest();
        request.setEmail("person@example.com");
        request.setPassword("correct-horse");

        var response = controller.loginUser(request);

        assertEquals(HttpStatus.OK, response.getStatusCode());
    }
}
