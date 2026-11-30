import 'package:studio_assets/character/look_three_view_preview.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:test/test.dart';

const _frontHash =
    'sha256:aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa';
const _leftHash =
    'sha256:bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb';
const _rightHash =
    'sha256:cccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccc';
const _fillHash =
    'sha256:dddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddd';

Matcher failsCode(String code) =>
    throwsA(isA<StudioException>().having((e) => e.code, 'code', code));

Map<String, Object?> look({
  String id = 'look-green-coat',
  String label = '绿衣',
  String wardrobe = 'green coat',
}) => {
  'id': id,
  'label': label,
  'era': 'contemporary',
  'wardrobe': wardrobe,
  'hairOverride': 'short',
  'makeup': null,
  'stateDescription': 'calm standing pose',
  'forbiddenChanges': const ['do not change face shape'],
  'referenceIds': const <String>[],
};

Map<String, Object?> ref({
  required String id,
  required String role,
  required String hash,
  String lookId = 'look-green-coat',
  String source = 'userProvided',
}) => {
  'id': id,
  'lookId': lookId,
  'role': role,
  'blobHash': hash,
  'expression': null,
  'source': source,
  'rightsId': 'rights-1',
};

void expectClosed(LookThreeViewPreview preview) {
  expect(preview.exact3dReconstructionClaimed, isFalse);
  expect(preview.identityPixelLocked, isFalse);
  expect(preview.i004Attached, isFalse);
  expect(preview.packMutated, isFalse);
  expect(preview.widgetTreeInvented, isFalse);
  expect(preview.semanticTreeWidgetInvented, isFalse);
  expect(preview.foundationAppRewritten, isFalse);
  expect(preview.faceRecognitionRun, isFalse);
  expect(preview.documentWrites, 0);
}

void main() {
  const api = LookThreeViewPreviewApi();

  test(
    'front-only Look is not three-view complete and missing sides are marked',
    () {
      final preview = api.preview(
        look: look(),
        references: [ref(id: 'ref-front', role: 'front', hash: _frontHash)],
      );
      expect(preview.lookId, 'look-green-coat');
      expect(preview.wardrobe, 'green coat');
      expect(preview.threeViewComplete, isFalse);
      expect(preview.missingRoles, containsAll(['left', 'right']));
      final left = preview.slots.firstWhere((s) => s.role == 'left');
      final right = preview.slots.firstWhere((s) => s.role == 'right');
      final front = preview.slots.firstWhere((s) => s.role == 'front');
      expect(left.missing, isTrue);
      expect(right.missing, isTrue);
      expect(left.presentedAsRealCapture, isFalse);
      expect(right.presentedAsRealCapture, isFalse);
      expect(front.presentedAsRealCapture, isTrue);
      expect(preview.slots.map((s) => s.role), lookReferenceRoles);
      expectClosed(preview);
      expect(
        () => api.refuseClaimThreeViewComplete(preview),
        failsCode(lookViewMissing),
      );
      expect(
        () => api.refusePresentMissingAsCapture(preview, 'left'),
        failsCode(lookViewMissing),
      );
    },
  );

  test('front plus both sides is three-view complete, but exact 3D and pixel lock stay refused', () {
    final preview = api.preview(
      look: look(),
      references: [
        ref(id: 'ref-front', role: 'front', hash: _frontHash),
        ref(id: 'ref-left', role: 'left', hash: _leftHash),
        ref(id: 'ref-right', role: 'right', hash: _rightHash),
      ],
    );
    expect(preview.threeViewComplete, isTrue);
    expect(preview.missingRoles, isNot(contains('front')));
    expect(preview.missingRoles, isNot(contains('left')));
    expect(preview.missingRoles, isNot(contains('right')));
    expect(preview.exact3dReconstructionClaimed, isFalse);
    expect(preview.identityPixelLocked, isFalse);
    expectClosed(preview);
    api.refuseClaimThreeViewComplete(preview);
    expect(
      api.refuseExact3dReconstruction,
      failsCode(exact3dReconstructionUnsupported),
    );
    expect(
      api.refuseIdentityPixelLock,
      failsCode(identityPixelLockUnsupported),
    );
  });

  test('syntheticApproved is not presented as a real capture', () {
    final preview = api.preview(
      look: look(),
      references: [
        ref(id: 'ref-front', role: 'front', hash: _frontHash),
        ref(
          id: 'ref-left',
          role: 'left',
          hash: _leftHash,
          source: 'syntheticApproved',
        ),
      ],
    );
    final left = preview.slots.firstWhere((s) => s.role == 'left');
    expect(left.present, isTrue);
    expect(left.presentedAsApprovedSynthetic, isTrue);
    expect(left.presentedAsRealCapture, isFalse);
    expect(preview.threeViewComplete, isFalse);
    expect(
      () => api.refusePresentMissingAsCapture(preview, 'left'),
      failsCode(syntheticPresentedAsCapture),
    );
    expectClosed(preview);
  });

  test(
    'unapproved generated fill is refused; approved fill does not overwrite',
    () {
      final preview = api.preview(
        look: look(),
        references: [ref(id: 'ref-front', role: 'front', hash: _frontHash)],
      );
      expect(
        () => api.admitGeneratedFill(
          preview: preview,
          role: 'left',
          blobHash: _fillHash,
          userApproved: false,
        ),
        failsCode(syntheticFillUnapproved),
      );
      final proposal = api.admitGeneratedFill(
        preview: preview,
        role: 'left',
        blobHash: _fillHash,
        userApproved: true,
      );
      expect(proposal.role, 'left');
      expect(proposal.source, 'syntheticApproved');
      expect(proposal.overwritesOriginal, isFalse);
      expect(proposal.packMutated, isFalse);
      expect(proposal.documentWrites, 0);
      expect(preview.slots.firstWhere((s) => s.role == 'left').missing, isTrue);
      expect(
        () => api.admitGeneratedFill(
          preview: preview,
          role: 'front',
          blobHash: _fillHash,
          userApproved: true,
        ),
        failsCode(originalReferenceOverwriteForbidden),
      );
    },
  );

  test(
    'I-004 attach and unknown roles are refused; look mismatch is refused',
    () {
      final preview = api.preview(look: look(), references: const []);
      expect(api.refuseI004Attach, failsCode(i004AssetAttachUnopened));
      expect(preview.i004Attached, isFalse);
      expect(
        () => api.preview(
          look: look(),
          references: [ref(id: 'bad', role: 'profile', hash: _frontHash)],
        ),
        failsCode(unknownReferenceRole),
      );
      expect(
        () => api.preview(
          look: look(),
          references: [
            ref(
              id: 'other',
              role: 'front',
              hash: _frontHash,
              lookId: 'look-other',
            ),
          ],
        ),
        failsCode(lookIdMismatch),
      );
      expectClosed(preview);
    },
  );

  test('preview does not invent a widget tree or rewrite FoundationApp', () {
    final preview = api.preview(
      look: look(),
      references: [ref(id: 'ref-front', role: 'front', hash: _frontHash)],
    );
    expect(preview.widgetTreeInvented, isFalse);
    expect(preview.semanticTreeWidgetInvented, isFalse);
    expect(preview.foundationAppRewritten, isFalse);
    expect(preview.faceRecognitionRun, isFalse);
    expect(preview.documentWrites, 0);
  });
}
