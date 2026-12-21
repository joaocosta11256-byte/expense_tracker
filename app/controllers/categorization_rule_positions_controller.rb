class CategorizationRulePositionsController < ApplicationController
  OFFSETS = { "up" => -1, "down" => 1 }.freeze

  def update
    rule = Current.user.categorization_rules.find(params[:categorization_rule_id])
    offset = OFFSETS[params[:direction]]
    return head :bad_request unless offset

    Current.user.with_lock do
      rules = Current.user.categorization_rules.ordered.to_a
      from = rules.index(rule) # nil if it was deleted since the lookup
      to = from && from + offset
      renumber(rules.insert(to, rules.delete_at(from))) if to&.between?(0, rules.size - 1)
    end
    redirect_to categorization_rules_path, status: :see_other
  end

  private
    # Renumbered 1..n, so the move is right even if two rules ever shared a position
    def renumber(rules)
      rules.each.with_index(1) { |rule, position| rule.update_columns(position: position) unless rule.position == position }
    end
end
