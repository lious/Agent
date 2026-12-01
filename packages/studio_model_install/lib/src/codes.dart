/// Official feature-gate, install, and pointer-lifecycle codes.
/// MODEL_NOT_INSTALLED is the s8u missing-pack gate.
/// MODEL_PACK_BAD_SIGNATURE is already admitted in studio_agent.
/// MODEL_MISSING_BLOCKS_MANUAL_EDIT is already admitted by ADR 0237.
library;

const modelNotInstalled = 'MODEL_NOT_INSTALLED';
const modelPackBadSignature = 'MODEL_PACK_BAD_SIGNATURE';
const modelPackDiskInsufficient = 'MODEL_PACK_DISK_INSUFFICIENT';
const modelPackTransferInterrupted = 'MODEL_PACK_TRANSFER_INTERRUPTED';
const modelMissingBlocksManualEdit = 'MODEL_MISSING_BLOCKS_MANUAL_EDIT';
const paidCloudAutoPromoteForbidden = 'PAID_CLOUD_AUTO_PROMOTE_FORBIDDEN';
const modelPackNotReady = 'MODEL_PACK_NOT_READY';
const modelPackBusy = 'MODEL_PACK_BUSY';
const modelPackMemoryInsufficient = 'MODEL_PACK_MEMORY_INSUFFICIENT';
const modelPackIllegalState = 'MODEL_PACK_ILLEGAL_STATE';
const licenseEvidenceMissing = 'LICENSE_EVIDENCE_MISSING';
const commercialLicenseRequired = 'COMMERCIAL_LICENSE_REQUIRED';
const untrustedModelPackFormat = 'UNTRUSTED_MODEL_PACK_FORMAT';

const localRecoveryRetry = 'retry';
const localRecoveryChangeParams = 'changeParams';
const localRecoverySupplement = 'supplement';

const localRecoveryOptions = [
  localRecoveryRetry,
  localRecoveryChangeParams,
  localRecoverySupplement,
];

/// Client gated-model download channel (Increment 4.71 / ADR 0354).
const gatedTokenRequired = 'GATED_TOKEN_REQUIRED';
const gatedAuthHostDisallowed = 'GATED_AUTH_HOST_DISALLOWED';
const gatedAuthUnauthorized = 'GATED_AUTH_UNAUTHORIZED';
const gatedLicenseNotAccepted = 'GATED_LICENSE_NOT_ACCEPTED';
