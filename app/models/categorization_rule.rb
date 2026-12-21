# A user's rule that gives a statement description a category: the first rule (by position) whose
# pattern the description contains wins. Case and accents don't matter; the pattern is plain text.
class CategorizationRule < ApplicationRecord
  MAX_PER_USER = 200
  MAX_PATTERN_LENGTH = 100

  belongs_to :user
  belongs_to :category

  before_validation :normalize_pattern
  before_create :append_to_list

  validates :pattern, presence: true, length: { maximum: MAX_PATTERN_LENGTH }
  validate :pattern_is_matchable_and_new
  validate :category_belongs_to_user
  validate :user_has_room, on: :create

  scope :ordered, -> { order(:position, :id) }

  # Compares text ignoring case, accents and spacing. Not I18n.transliterate: it turns non-Latin text into "?".
  # Stray bytes are dropped rather than raised on, so one bad cell can't fail a whole import. Dropping every
  # combining mark also merges some words in Indic and Thai scripts: fine for the Latin statements this serves.
  def self.normalize(text)
    text.to_s.dup.force_encoding(Encoding::UTF_8).scrub("").unicode_normalize(:nfd).gsub(/\p{Mn}/, "").downcase(:fold).squish
  end

  # The category of the first rule whose pattern is in the description, or nil. `rules` is loaded by the
  # caller, already ordered and from one user, so a long statement doesn't query once per row.
  def self.category_for(description, rules)
    text = normalize(description)
    return if text.empty?

    rules.find { |rule| text.include?(rule.normalized_pattern) }&.category
  end

  private
    def normalize_pattern
      self.pattern = pattern.to_s.strip
      self.normalized_pattern = self.class.normalize(pattern)
    end

    # Errors go on :pattern, the field the user typed. The unique index backs the duplicate check up.
    def pattern_is_matchable_and_new
      return if pattern.blank?

      if normalized_pattern.empty?
        errors.add(:pattern, "needs more than accents or spaces")
      elsif user && user.categorization_rules.where.not(id: id).exists?(normalized_pattern: normalized_pattern)
        errors.add(:pattern, "is already used by another rule")
      end
    end

    def category_belongs_to_user
      errors.add(:category, "must be one of your categories") if category && category.user_id != user_id
    end

    def user_has_room
      errors.add(:base, "You can have at most #{MAX_PER_USER} rules") if user && user.categorization_rules.count >= MAX_PER_USER
    end

    def append_to_list
      self.position = (user.categorization_rules.maximum(:position) || 0) + 1
    end
end
