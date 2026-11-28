import 'dart:io';

import 'package:basic_utils/basic_utils.dart';

/// 測試裡扮演看板端時用的加密設定：跟真的看板端一樣，一把臨時金鑰加一張自簽憑證。
SecurityContext testServerContext() {
  final pair = CryptoUtils.generateEcKeyPair();
  final privateKey = pair.privateKey as ECPrivateKey;
  final csr = X509Utils.generateEccCsrPem(
    const {'CN': 'cam-board-test'},
    privateKey,
    pair.publicKey as ECPublicKey,
  );
  return SecurityContext()
    ..useCertificateChainBytes(
      X509Utils.generateSelfSignedCertificate(privateKey, csr, 30).codeUnits,
    )
    ..usePrivateKeyBytes(
      CryptoUtils.encodeEcPrivateKeyToPem(privateKey).codeUnits,
    );
}
