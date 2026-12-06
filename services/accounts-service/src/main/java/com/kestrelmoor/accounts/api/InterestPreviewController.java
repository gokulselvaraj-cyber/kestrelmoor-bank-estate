package com.kestrelmoor.accounts.api;

import com.kestrelmoor.accounts.api.dto.InterestPreviewResponse;
import com.kestrelmoor.accounts.service.InterestPreviewService;
import jakarta.validation.constraints.Max;
import jakarta.validation.constraints.Min;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.validation.annotation.Validated;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

@RestController
@Validated
@ConditionalOnProperty(name = "features.interest-preview", havingValue = "true")
public class InterestPreviewController {

    private final InterestPreviewService previews;

    public InterestPreviewController(InterestPreviewService previews) {
        this.previews = previews;
    }

    @GetMapping("/v1/accounts/{accountId}/interest-preview")
    public InterestPreviewResponse preview(@PathVariable String accountId,
                                           @RequestParam(defaultValue = "30") @Min(1) @Max(366) int days) {
        return previews.preview(accountId, days);
    }
}
