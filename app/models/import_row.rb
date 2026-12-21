# One line of an uploaded statement. The cells are the statement's text, so they are encrypted.
class ImportRow < ApplicationRecord
  belongs_to :import

  serialize :cells, coder: JSON
  encrypts :cells
end
