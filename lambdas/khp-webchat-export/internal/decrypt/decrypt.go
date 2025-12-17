// Package decrypt provides AES-256-CBC decryption for CTL encrypted data.
package decrypt

import (
	"crypto/aes"
	"crypto/cipher"
	"encoding/base64"
	"encoding/hex"
	"encoding/json"
	"fmt"
	"strings"
)

const CipherPrefix = "aes256cbc#v0#"

type payload struct {
	IV string `json:"iv"`
	CT string `json:"ct"`
}

// Decrypt decrypts a CTL AES-256-CBC encrypted string.
// Returns original string if not encrypted, empty string if nil.
func Decrypt(encrypted string, hexKey string) string {
	if encrypted == "" || !strings.HasPrefix(encrypted, CipherPrefix) {
		return encrypted
	}

	// Parse JSON payload
	var p payload
	if err := json.Unmarshal([]byte(encrypted[len(CipherPrefix):]), &p); err != nil {
		return fmt.Sprintf("Error: %v", err)
	}

	// Decode key, IV, and ciphertext
	key, _ := hex.DecodeString(hexKey)
	iv, _ := base64.StdEncoding.DecodeString(p.IV)
	ct, _ := base64.StdEncoding.DecodeString(p.CT)

	// Decrypt
	block, err := aes.NewCipher(key)
	if err != nil {
		return fmt.Sprintf("Error: %v", err)
	}
	cipher.NewCBCDecrypter(block, iv).CryptBlocks(ct, ct)

	// Remove PKCS7 padding
	padLen := int(ct[len(ct)-1])
	return string(ct[:len(ct)-padLen])
}
