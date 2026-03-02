# Security Policy

## Reporting a Vulnerability
Please do not open public issues for security vulnerabilities.

Report vulnerabilities privately by contacting the repository owner through GitHub security channels, or by opening a private security advisory in this repository.

When reporting, include:
- A clear description of the issue and impact.
- Reproduction steps or proof of concept.
- A suggested fix or mitigation (if available).

## Secret Handling Policy
- Never commit credentials, API keys, access tokens, or webhook URLs.
- Use environment variables or secret managers for sensitive values.
- Rotate any secret immediately if it is exposed.
- Pull requests are scanned for potential leaks; findings must be resolved before merge.
