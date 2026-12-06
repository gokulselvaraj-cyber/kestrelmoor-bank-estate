CREATE TABLE accounts.ledger_status_feed (
    feed_date         DATE          NOT NULL,
    sort_code         VARCHAR(8)    NOT NULL,
    account_number    VARCHAR(8)    NOT NULL,
    ledger_status     CHAR(1)       NOT NULL,
    PRIMARY KEY (feed_date, sort_code, account_number)
);
