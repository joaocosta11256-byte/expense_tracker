class Category < ApplicationRecord
    has_many :entries, dependent: :destroy
    validates :name, presence: true
    validates :kind, inclusion: {in: %w[expense income], message: "%{value} is not a valid kind"}
end
