package com.kestrelmoor.accounts.api;

import com.kestrelmoor.accounts.api.dto.StandingOrderRequest;
import com.kestrelmoor.accounts.api.dto.StandingOrderView;
import com.kestrelmoor.accounts.service.StandingOrderService;
import jakarta.validation.Valid;
import java.util.List;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.web.bind.annotation.DeleteMapping;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/v1/accounts/{accountId}/standing-orders")
public class StandingOrderController {

    private final StandingOrderService orders;

    public StandingOrderController(StandingOrderService orders) {
        this.orders = orders;
    }

    @GetMapping
    public List<StandingOrderView> list(@PathVariable String accountId) {
        return orders.list(accountId);
    }

    @PostMapping
    @ResponseStatus(HttpStatus.CREATED)
    public StandingOrderView create(@PathVariable String accountId, @Valid @RequestBody StandingOrderRequest req) {
        return orders.create(accountId, req);
    }

    @DeleteMapping("/{standingOrderId}")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    public void cancel(@PathVariable String accountId, @PathVariable UUID standingOrderId) {
        orders.cancel(accountId, standingOrderId);
    }
}
