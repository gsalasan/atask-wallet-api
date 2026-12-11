class Stock < ApplicationRecord
  include Walletable # a stock holds money too (e.g. as the counterparty of a purchase)

  normalizes :symbol, with: ->(symbol) { symbol.strip.upcase }

  validates :symbol, presence: true, uniqueness: true
  validates :name, presence: true

  # No user controls a stock wallet: it can receive transfers, but nobody can spend from it via the API.
end
