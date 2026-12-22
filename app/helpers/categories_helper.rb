module CategoriesHelper
  # Always next to the category's name: the colour alone doesn't say which one it is
  def category_color_mark(color)
    tag.span(class: "inline-block size-3.5 shrink-0 rounded-sm forced-color-adjust-none", style: "background-color: #{color}", aria: { hidden: true })
  end

  # { "#00549C" => "Food and Rent" }, without the category being edited
  def category_colors_in_use(category)
    category.user.categories.where.not(id: category.id).order(:name).pluck(:color, :name)
      .group_by(&:first).transform_values { |pairs| pairs.map(&:last).to_sentence }
  end

  # What the picker starts with. A refused value isn't repeated.
  def custom_category_color(category)
    return Category::Color::CUSTOM_DEFAULT if category.color.in?(Category::Color::SUGGESTED.values)

    category.color.to_s[Category::Color::FORMAT] || Category::Color::CUSTOM_DEFAULT
  end
end
