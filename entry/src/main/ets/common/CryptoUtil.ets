import { cryptoFramework } from '@kit.CryptoArchitectureKit';
import { util } from '@kit.ArkTS';
import { Result, runCatching } from './Result';

const HEX_CHARS: string = '0123456789abcdef';
const RSA_MODULUS_HEX: string = 'bbf5df0eb748426f1c522120bac7c482c1306ca454b394b28725462aa0536ed534916b0e2111890e9ef11a2f5572a3157a1d7703af3c18bda15969968f40f1677c21d9cb9750c3172689f8121ea4bea0a5f0e3462ce1c548aa753977dd12ec459245d060957e3cf6396a55a35c412903c764d8982f836c0abd155fc1534f4849';
const RSA_EXPONENT: bigint = BigInt('65537');
const RSA_BLOCK_SIZE: number = 128;
const RSA_PLAIN_BLOCK_SIZE: number = 117;

export function bytesToHex(bytes: Uint8Array): string {
  let output: string = '';
  for (let index = 0; index < bytes.length; index++) {
    const value: number = bytes[index];
    output += HEX_CHARS.charAt((value >> 4) & 0x0f);
    output += HEX_CHARS.charAt(value & 0x0f);
  }
  return output;
}

export function hexToBytes(hex: string): Uint8Array {
  const clean: string = hex.trim();
  const length: number = Math.floor(clean.length / 2);
  const output: Uint8Array = new Uint8Array(length);
  for (let index = 0; index < length; index++) {
    output[index] = parseInt(clean.substring(index * 2, index * 2 + 2), 16);
  }
  return output;
}

export function encodeUtf8(input: string): Uint8Array {
  const encoder: util.TextEncoder = new util.TextEncoder();
  return encoder.encodeInto(input);
}

export function decodeUtf8(bytes: Uint8Array): string {
  const decoder: util.TextDecoder = util.TextDecoder.create('utf-8');
  return decoder.decodeToString(bytes);
}

export function md5Hex(input: string): string {
  const md: cryptoFramework.Md = cryptoFramework.createMd('MD5');
  md.updateSync({ data: encodeUtf8(input) });
  const digest: cryptoFramework.DataBlob = md.digestSync();
  return bytesToHex(digest.data);
}

export function sha256Hex(input: string): string {
  const md: cryptoFramework.Md = cryptoFramework.createMd('SHA256');
  md.updateSync({ data: encodeUtf8(input) });
  const digest: cryptoFramework.DataBlob = md.digestSync();
  return bytesToHex(digest.data);
}

export function aesEncryptBase64(plainText: string, key: string): string {
  const keyBytes: Uint8Array = encodeUtf8(key);
  const generator: cryptoFramework.SymKeyGenerator = cryptoFramework.createSymKeyGenerator('AES128');
  const symKey: cryptoFramework.SymKey = generator.convertKeySync({ data: keyBytes });
  const ivSpec: cryptoFramework.IvParamsSpec = { algName: 'IvParamsSpec', iv: { data: keyBytes } };
  const cipher: cryptoFramework.Cipher = cryptoFramework.createCipher('AES128|CBC|PKCS7');
  cipher.initSync(cryptoFramework.CryptoMode.ENCRYPT_MODE, symKey, ivSpec);
  const output: cryptoFramework.DataBlob = cipher.doFinalSync({ data: encodeUtf8(plainText) });
  const base64: util.Base64Helper = new util.Base64Helper();
  return base64.encodeToStringSync(output.data);
}

function decryptWithSpec(algorithm: string, keyAlgorithm: string, keyBytes: Uint8Array, cipherBytes: Uint8Array): string {
  const generator: cryptoFramework.SymKeyGenerator = cryptoFramework.createSymKeyGenerator(keyAlgorithm);
  const symKey: cryptoFramework.SymKey = generator.convertKeySync({ data: keyBytes });
  const cipher: cryptoFramework.Cipher = cryptoFramework.createCipher(algorithm);
  cipher.initSync(cryptoFramework.CryptoMode.DECRYPT_MODE, symKey, null);
  const output: cryptoFramework.DataBlob = cipher.doFinalSync({ data: cipherBytes });
  return decodeUtf8(output.data);
}

function isPrintableText(text: string): boolean {
  if (text.length === 0) {
    return false;
  }
  for (let index = 0; index < text.length; index++) {
    const code: number = text.charCodeAt(index);
    if (code === 0xfffd) {
      return false;
    }
    if (code < 0x20 && code !== 0x09 && code !== 0x0a && code !== 0x0d) {
      return false;
    }
    if (code === 0x7f) {
      return false;
    }
  }
  return true;
}

export function desDecryptHex(cipherHex: string, keyText: string): string {
  const keyBytes: Uint8Array = encodeUtf8(keyText);
  const cipherBytes: Uint8Array = hexToBytes(cipherHex);
  const tripleKey: Uint8Array = new Uint8Array(24);
  tripleKey.set(keyBytes, 0);
  tripleKey.set(keyBytes, 8);
  tripleKey.set(keyBytes, 16);
  const singleAlgorithms: string[] = ['3DES192|ECB|PKCS7', '3DES192|ECB|PKCS5Padding'];
  let lastResult: Result<string> | null = null;
  for (const algorithm of singleAlgorithms) {
    const result: Result<string> = runCatching<string>((): string => decryptWithSpec(algorithm, '3DES192', tripleKey, cipherBytes));
    if (result.isSuccess && result.data !== null && isPrintableText(result.data)) {
      return result.data;
    }
    lastResult = result;
  }
  const desAlgorithms: string[] = ['DES64|ECB|PKCS7', 'DES64|ECB|PKCS5Padding', 'DES|ECB|PKCS5Padding'];
  for (const algorithm of desAlgorithms) {
    const result: Result<string> = runCatching<string>((): string => decryptWithSpec(algorithm, 'DES', keyBytes, cipherBytes));
    if (result.isSuccess && result.data !== null && isPrintableText(result.data)) {
      return result.data;
    }
    lastResult = result;
  }
  if (lastResult !== null && !lastResult.isSuccess && lastResult.error !== null) {
    throw new Error(lastResult.error);
  }
  throw new Error('DES decrypt failed');
}

function bytesToBigInt(bytes: Uint8Array): bigint {
  let value: bigint = BigInt(0);
  for (let index = 0; index < bytes.length; index++) {
    value = (value << BigInt(8)) + BigInt(bytes[index]);
  }
  return value;
}

function bigIntToBytes(value: bigint, length: number): Uint8Array {
  const output: Uint8Array = new Uint8Array(length);
  let current: bigint = value;
  for (let index = length - 1; index >= 0; index--) {
    output[index] = Number(current & BigInt(255));
    current = current >> BigInt(8);
  }
  return output;
}

function modPow(baseValue: bigint, exponent: bigint, modulus: bigint): bigint {
  let result: bigint = BigInt(1);
  let base: bigint = baseValue % modulus;
  let power: bigint = exponent;
  while (power > BigInt(0)) {
    if ((power & BigInt(1)) === BigInt(1)) {
      result = (result * base) % modulus;
    }
    power = power >> BigInt(1);
    base = (base * base) % modulus;
  }
  return result;
}

function concatByteArrays(chunks: Uint8Array[]): Uint8Array {
  let total: number = 0;
  for (const chunk of chunks) {
    total += chunk.length;
  }
  const output: Uint8Array = new Uint8Array(total);
  let offset: number = 0;
  for (const chunk of chunks) {
    output.set(chunk, offset);
    offset += chunk.length;
  }
  return output;
}

export function rsaDecryptBase64(input: string): string | null {
  const result: Result<string> = runCatching<string>((): string => {
    const base64: util.Base64Helper = new util.Base64Helper();
    const encrypted: Uint8Array = base64.decodeSync(input);
    const modulus: bigint = BigInt('0x' + RSA_MODULUS_HEX);
    const chunks: Uint8Array[] = [];
    let offset: number = 0;
    while (offset < encrypted.length) {
      const end: number = Math.min(offset + RSA_BLOCK_SIZE, encrypted.length);
      const blockBytes: Uint8Array = encrypted.slice(offset, end);
      const padded: Uint8Array = new Uint8Array(RSA_BLOCK_SIZE);
      padded.set(blockBytes, RSA_BLOCK_SIZE - blockBytes.length);
      const cipherValue: bigint = bytesToBigInt(padded);
      const plainValue: bigint = modPow(cipherValue, RSA_EXPONENT, modulus);
      const plainBlock: Uint8Array = bigIntToBytes(plainValue, RSA_BLOCK_SIZE);
      if (plainBlock[0] !== 0 || plainBlock[1] !== 1) {
        throw new Error('invalid rsa block');
      }
      let separator: number = -1;
      for (let index = 2; index < plainBlock.length; index++) {
        if (plainBlock[index] === 0) {
          separator = index;
          break;
        }
      }
      if (separator < 0) {
        throw new Error('invalid rsa padding');
      }
      chunks.push(plainBlock.slice(separator + 1));
      offset = end;
    }
    return decodeUtf8(concatByteArrays(chunks));
  });
  if (!result.isSuccess || result.data === null) {
    return null;
  }
  return result.data;
}

export function rsaEncryptPkcs1Base64(plainText: string): string {
  const plain: Uint8Array = encodeUtf8(plainText);
  const modulus: bigint = BigInt('0x' + RSA_MODULUS_HEX);
  const base64: util.Base64Helper = new util.Base64Helper();
  const chunks: Uint8Array[] = [];
  let offset: number = 0;
  while (offset < plain.length) {
    const end: number = Math.min(offset + RSA_PLAIN_BLOCK_SIZE, plain.length);
    const part: Uint8Array = plain.slice(offset, end);
    const block: Uint8Array = new Uint8Array(RSA_BLOCK_SIZE);
    block[0] = 0;
    block[1] = 2;
    const paddingLength: number = RSA_BLOCK_SIZE - 3 - part.length;
    for (let index = 0; index < paddingLength; index++) {
      let randomValue: number = 0;
      while (randomValue === 0) {
        randomValue = Math.floor(Math.random() * 255) + 1;
      }
      block[2 + index] = randomValue;
    }
    block[2 + paddingLength] = 0;
    block.set(part, 3 + paddingLength);
    const message: bigint = bytesToBigInt(block);
    const encrypted: bigint = modPow(message, RSA_EXPONENT, modulus);
    chunks.push(bigIntToBytes(encrypted, RSA_BLOCK_SIZE));
    offset = end;
  }
  return base64.encodeToStringSync(concatByteArrays(chunks));
}

export function randomHex(length: number): string {
  const chars: string = '0123456789abcdef';
  let output: string = '';
  for (let index = 0; index < length; index++) {
    output += chars.charAt(Math.floor(Math.random() * chars.length));
  }
  return output;
}

export function randomUuid(): string {
  const template: string = 'xxxxxxxx-xxxx-4xxx-yxxx-xxxxxxxxxxxx';
  let output: string = '';
  for (let index = 0; index < template.length; index++) {
    const current: string = template.charAt(index);
    if (current === 'x') {
      output += randomHex(1);
    } else if (current === 'y') {
      const values: string = '89ab';
      output += values.charAt(Math.floor(Math.random() * values.length));
    } else {
      output += current;
    }
  }
  return output;
}

export function randomBetweenRange(center: number, range: number): number {
  const offset: number = (Math.random() * 2 - 1) * range;
  return center + offset;
}

export function formatCoordinate(value: number): string {
  return value.toFixed(6);
}

export function randomDeviceCode(): string {
  const seed: string = randomUuid().replace(/-/g, '') + randomUuid();
  const md: cryptoFramework.Md = cryptoFramework.createMd('SHA256');
  md.updateSync({ data: encodeUtf8(seed) });
  const digest: cryptoFramework.DataBlob = md.digestSync();
  const combined: Uint8Array = new Uint8Array(digest.data.length * 2);
  combined.set(digest.data, 0);
  combined.set(digest.data, digest.data.length);
  const base64: util.Base64Helper = new util.Base64Helper();
  return base64.encodeToStringSync(combined);
}