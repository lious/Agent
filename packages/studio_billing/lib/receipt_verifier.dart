import 'package:studio_contracts/studio_contracts.dart';

import 'billing_codes.dart';
import 'entitlement_ledger.dart';

/// Receipt / transaction verification port. Production mode always
/// refuses client-self-signed proofs (`UNTRUSTED_PROOF`). Delivery
/// goes through the official I-053 [EntitlementLedger] so a duplicate
/// store+app+transactionKey cannot grant twice.
abstract interface class ReceiptVerifierPort {
  bool get productionMode;
  bool get paidApiCalled;
  DeliveryReceipt verify(StoreProof proof);
  DeliveryReceipt acknowledge(StoreProof proof);
}

final class LedgerReceiptVerifier implements ReceiptVerifierPort {
  LedgerReceiptVerifier({
    required this.ledger,
    this.productionMode = true,
  });

  final EntitlementLedger ledger;

  @override
  final bool productionMode;

  @override
  bool get paidApiCalled => ledger.paidApiCalled;

  @override
  DeliveryReceipt verify(StoreProof proof) {
    if (proof.kind == StoreProofKind.clientSigned) {
      throw const StudioException('UNTRUSTED_PROOF', 'clientSigned');
    }
    if (proof.kind == StoreProofKind.pending ||
        proof.kind == StoreProofKind.unverified) {
      final receipt = ledger.verifyAndDeliver(proof);
      if (!receipt.granted) {
        throw const StudioException(purchaseUnverified, 'receipt');
      }
      return receipt;
    }
    return ledger.verifyAndDeliver(proof);
  }

  @override
  DeliveryReceipt acknowledge(StoreProof proof) => verify(proof);
}
