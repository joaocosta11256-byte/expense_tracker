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

  test "another user's category is not found as JSON" do
    get category_url(categories(:rent), format: :json)
    assert_response :not_found
  end
end
