# 0005. Backend for frontend for the web app

- Status: Accepted
- Date: 2023-09-08

## Decision

The web app talks only to gateway-bff, which calls the services. The browser never calls services directly.

## Why

Keeps tokens and internal URLs out of the browser and lets us shape responses for the screens.
