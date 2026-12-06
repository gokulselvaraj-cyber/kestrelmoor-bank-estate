package com.kestrelmoor.payments.api;

import com.kestrelmoor.payments.api.dto.ErrorResponse;
import com.kestrelmoor.payments.service.PaymentRefusedException;
import java.time.Instant;
import java.util.Map;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.ExceptionHandler;
import org.springframework.web.bind.annotation.RestControllerAdvice;

@RestControllerAdvice
public class ApiExceptionHandler {

    private static final Map<String, HttpStatus> STATUS = Map.of(
            "NOT_FOUND", HttpStatus.NOT_FOUND,
            "UNKNOWN_PAYEE", HttpStatus.UNPROCESSABLE_ENTITY,
            "NOT_ACCOUNT_OWNER", HttpStatus.FORBIDDEN,
            "SINGLE_LIMIT", HttpStatus.UNPROCESSABLE_ENTITY,
            "DAILY_LIMIT", HttpStatus.UNPROCESSABLE_ENTITY,
            "POSSIBLE_DUPLICATE", HttpStatus.CONFLICT);

    @ExceptionHandler(PaymentRefusedException.class)
    public ResponseEntity<ErrorResponse> refused(PaymentRefusedException e) {
        HttpStatus status = STATUS.getOrDefault(e.code(), HttpStatus.BAD_REQUEST);
        return ResponseEntity.status(status).body(new ErrorResponse(e.code(), e.getMessage(), Instant.now()));
    }
}
