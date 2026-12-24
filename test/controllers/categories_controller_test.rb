require "test_helper"

class CategoriesControllerTest < ActionDispatch::IntegrationTest
  setup do
    @category = categories(:food)
    sign_in_as users(:one)
  end

  test "should get index" do
    get categories_url
    assert_response :success
  end

  test "should get new" do
    get new_category_url
    assert_response :success
  end

  test "should create category" do
    assert_difference("Category.count") do
      post categories_url, params: { category: { kind: @category.kind, name: @category.name } }
    end

    assert_redirected_to category_url(Category.last)
    assert_equal users(:one), Category.last.user
  end

  test "a budget with more than two decimals is refused instead of rounded" do
    patch category_url(@category), params: { category: { budget_limit: "100.005" } }
    assert_response :unprocessable_content
    assert_match "Budget limit must have at most two decimals", response.body
    assert_nil @category.reload.budget_limit
  end

  test "should show category" do
    get category_url(@category)
    assert_response :success
  end

  test "should get edit" do
    get edit_category_url(@category)
    assert_response :success
  end

  test "should update category" do
    patch category_url(@category), params: { category: { kind: @category.kind, name: @category.name } }
    assert_redirected_to category_url(@category)
  end

  test "should destroy category" do
    assert_difference("Category.count", -1) do
      delete category_url(@category)
    end

    assert_redirected_to categories_url
  end

  test "index only lists the current user's categories" do
    get categories_url
    assert_match "Food", response.body
    refute_match "Rent", response.body
  end

  test "another user's category is not found" do
    other = categories(:rent)

    get category_url(other)
    assert_response :not_found

    patch category_url(other), params: { category: { name: "Hijacked" } }
    assert_response :not_found
    assert_equal "Rent", other.reload.name

    assert_no_difference("Category.count") { delete category_url(other) }
    assert_response :not_found
  end

  test "redirects to sign in when not authenticated" do
    sign_out
    get categories_url
    assert_redirected_to new_session_url
  end

  test "user_id cannot be mass-assigned" do
    post categories_url, params: { category: { name: "Gift", kind: "income", user_id: users(:two).id } }
    assert_equal users(:one), Category.last.user
  end

  test "the form suggests a free colour and offers the others" do
    get new_category_url
    assert_select "input[type=radio][name='category[color]']", count: 13
    assert_select "input[type=radio][checked]", count: 1
    assert_select "input[type=radio][checked][value=?]", Category::Color::SUGGESTED.values.third
  end

  test "the form keeps a colour of the person's own under Other colour" do
    @category.update!(color: "#123456")
    get edit_category_url(@category)
    assert_select "input[type=radio][checked]", count: 1
    assert_select "input[type=radio][checked][value=other]"
    assert_select "input[type=color][value=?]", "#123456"
  end

  test "saves a suggested colour and ignores the other field" do
    patch category_url(@category), params: { category: { color: "#B40000", custom_color: "#123456" } }
    assert_equal "#B40000", @category.reload.color
  end

  test "saves another colour" do
    patch category_url(@category), params: { category: { color: "other", custom_color: "#abcdef" } }
    assert_equal "#ABCDEF", @category.reload.color
  end

  test "a colour that isn't one is refused and never reaches the page as it was sent" do
    [ "red;}</style><script>alert(1)</script>", "other", "#00549C\" onload=\"alert(1)" ].each do |value|
      patch category_url(@category), params: { category: { color: value } }
      assert_response :unprocessable_content
      assert_no_match "<script>alert", response.body
      assert_no_match %(" onload="), response.body
      patch category_url(@category), params: { category: { color: "other", custom_color: value } }
      assert_response :unprocessable_content
      assert_no_match "<script>alert", response.body
      assert_no_match %(" onload="), response.body
    end
    assert_equal "#00549C", @category.reload.color
  end

  test "a colour sent as a list or a hash is ignored" do
    [ [ "#B40000" ], { a: "#B40000" } ].each do |value|
      patch category_url(@category), params: { category: { name: "Food", color: value } }
      assert_equal "#00549C", @category.reload.color
    end
  end

  test "warns after saving a colour already used, naming only the person's own categories" do
    categories(:rent).update!(color: "#9C780C")
    patch category_url(@category), params: { category: { color: "#9C780C" } }
    follow_redirect!
    assert_select "#color_warnings", text: /Already used by Salary\./
    assert_no_match "Rent", response.body

    get category_url(@category)
    assert_select "#color_warnings", count: 0
  end

  test "warns after saving a colour that is hard to see" do
    patch category_url(@category), params: { category: { color: "other", custom_color: "#FFFFF0" } }
    follow_redirect!
    assert_select "#color_warnings", text: /Hard to see/
  end

  test "renaming a category doesn't bring its colour warning back" do
    @category.update!(color: categories(:salary).color)
    patch category_url(@category), params: { category: { name: "Groceries", color: @category.color } }
    follow_redirect!
    assert_select "#color_warnings", count: 0
  end

  test "category names are escaped in the warnings" do
    categories(:salary).update!(name: "<b>Pay</b>")
    patch category_url(@category), params: { category: { color: categories(:salary).color } }

    [ category_url(@category), edit_category_url(@category) ].each do |page|
      get page
      assert_match "Already used by", response.body
      assert_match "&lt;b&gt;Pay&lt;/b&gt;", response.body
      assert_no_match "<b>Pay</b>", response.body
    end
  end

  test "the form doesn't mention other people's categories" do
    [ new_category_url, edit_category_url(@category) ].each do |page|
      get page
      assert_match "Salary", response.body
      assert_no_match "Rent", response.body
    end
  end

  test "warns after creating a category with a colour already used" do
    post categories_url, params: { category: { name: "Books", kind: "expense", color: @category.color } }
    follow_redirect!
    assert_select "#color_warnings", text: /Already used by Food\./
  end

  test "JSON includes the colour and leaves no warning for the next page" do
    @category.update!(color: categories(:salary).color)
    post categories_url(format: :json), params: { category: { name: "Books", kind: "expense", color: "#b40000" } }
    assert_response :created
    assert_equal "#B40000", response.parsed_body["color"]
    patch category_url(Category.last, format: :json), params: { category: { color: "#006C48" } }
    assert_response :success

    get category_url(@category)
    assert_select "#color_warnings", count: 0
  end

  test "another colour that is missing or isn't one is refused on create too" do
    [ {}, { custom_color: "" }, { custom_color: [ "#B40000" ] }, { custom_color: { a: "#B40000" } } ].each do |custom|
      assert_no_difference("Category.count") do
        post categories_url, params: { category: { name: "Books", kind: "expense", color: "other", **custom } }
      end
      assert_response :unprocessable_content
    end
  end

  test "the form shows from the start that a colour is hard to see" do
    get edit_category_url(@category)
    assert_select "p[hidden]", text: /Hard to see/
    @category.update!(color: "#FFFFF0")
    get edit_category_url(@category)
    assert_select "p:not([hidden])", text: /Hard to see/
  end

  test "the list shows each colour next to the name" do
    get categories_url
    assert_select "#category_#{@category.id} [style*=?]", "#00549C"
  end

  test "another user's category is not found as JSON" do
    get category_url(categories(:rent), format: :json)
    assert_response :not_found
  end
end
