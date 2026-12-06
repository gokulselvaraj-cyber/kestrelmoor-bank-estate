package com.kestrelmoor.accounts.api;

import com.kestrelmoor.accounts.api.dto.HoldRequest;
import com.kestrelmoor.accounts.api.dto.HoldResponse;
import com.kestrelmoor.accounts.service.HoldService;
import jakarta.validation.Valid;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.web.bind.annotation.DeleteMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/v1/accounts/{accountId}/holds")
public class HoldController {

    private final HoldService holds;

    public HoldController(HoldService holds) {
        this.holds = holds;
    }

    @PostMapping
    @ResponseStatus(HttpStatus.CREATED)
    public HoldResponse place(@PathVariable String accountId, @Valid @RequestBody HoldRequest request) {
        return holds.place(accountId, request);
    }

    @DeleteMapping("/{holdId}")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    public void release(@PathVariable String accountId, @PathVariable UUID holdId) {
        holds.release(accountId, holdId);
    }
}
