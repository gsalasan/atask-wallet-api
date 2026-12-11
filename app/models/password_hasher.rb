# Password hashing with PBKDF2-HMAC-SHA256 from OpenSSL (Ruby stdlib).
# No bcrypt / argon2 gem on purpose: the take-home forbids external gems.
#
# Stored format: "pbkdf2_sha256$<iterations>$<salt_hex>$<hash_hex>"
module PasswordHasher
  ALGORITHM = "pbkdf2_sha256".freeze
  DEFAULT_ITERATIONS = 600_000 # OWASP (2023) minimum for PBKDF2-HMAC-SHA256
  SALT_BYTES = 16
  KEY_BYTES = 32

  class << self
    attr_writer :iterations

    def iterations
      @iterations || DEFAULT_ITERATIONS
    end

    def digest(password)
      salt = SecureRandom.random_bytes(SALT_BYTES)
      hash = derive(password.to_s, salt, iterations)

      [ ALGORITHM, iterations, salt.unpack1("H*"), hash.unpack1("H*") ].join("$")
    end

    def verify?(password, stored_digest)
      algorithm, iterations, salt_hex, hash_hex = stored_digest.to_s.split("$", 4)
      return false unless algorithm == ALGORITHM && iterations.to_i.positive? && salt_hex && hash_hex

      actual = derive(password.to_s, [ salt_hex ].pack("H*"), iterations.to_i)
      ActiveSupport::SecurityUtils.secure_compare(actual.unpack1("H*"), hash_hex) # constant time
    end

    # Used when the email is unknown, so "unknown user" and "wrong password"
    # take the same time (avoids leaking which emails exist).
    def dummy_digest
      @dummy_digest ||= digest("not-a-real-password")
    end

    private

    def derive(password, salt, iterations)
      OpenSSL::KDF.pbkdf2_hmac(
        password,
        salt: salt,
        iterations: iterations,
        length: KEY_BYTES,
        hash: "sha256"
      )
    end
  end
end
