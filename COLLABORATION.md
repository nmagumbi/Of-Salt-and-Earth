# Collaboration protocol

Nicholas is project director and final release approver. ChatGPT and Grok alternate implementer and independent reviewer roles. Use issues for scope, feature branches for changes, and pull requests for review. Each review must identify commit SHA, file and line, severity, evidence, proposed fix, and reproducible test; distinguish confirmed defects from hypotheses. Resolve disagreements with evidence and tests, not model agreement. No automatic merge or publication without Nicholas's approval. Never commit credentials, SavedVariables, private journals or personal data. Grok access is not yet connected; relay reviews manually until a supported integration is established.

## Review gates
- Lua syntax and API compatibility
- Scripture fidelity, provenance and license
- SavedVariables migration and privacy
- UI accessibility and performance
- Packaging and live Forever testing
- Owner approval
