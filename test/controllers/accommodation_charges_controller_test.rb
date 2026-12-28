require 'test_helper'

class AccommodationChargesControllerTest < ActionController::TestCase
  setup do
    @company = create(:company)
    login_user @company.user, signin_path
    @charge = create(:accommodation_charge, company: @company)
  end

  test "should get index" do
    get :index, params: { company_id: @company.id }
    assert_response :success
    assert_equal [@charge], assigns(:accommodation_charges).to_a
  end

  test "should get new" do
    get :new, params: { company_id: @company.id }
    assert_response :success
    assert_equal @company, assigns(:accommodation_charge).company
  end

  test "should create accommodation_charge" do
    assert_difference('@company.accommodation_charges.count') do
      post :create, params: { company_id: @company.id, accommodation_charge: { name: '東京', amount: 9000 } }
    end
    assert_redirected_to company_accommodation_charges_path(@company)
    assert_equal 9000, @company.accommodation_charges.find_by!(name: '東京').amount
  end

  test "should show accommodation_charge" do
    get :show, params: { company_id: @company.id, id: @charge.id }
    assert_response :success
    assert_equal @charge, assigns(:accommodation_charge)
    assert_select "a[href=?]", edit_company_accommodation_charge_path(@company, @charge)
    assert_select "a[href=?]", company_accommodation_charges_path(@company)
  end

  test "should get edit" do
    get :edit, params: { company_id: @company.id, id: @charge.id }
    assert_response :success
    assert_equal @charge, assigns(:accommodation_charge)
  end

  test "should update accommodation_charge" do
    patch :update, params: { company_id: @company.id, id: @charge.id, accommodation_charge: { name: '大阪', amount: 8000 } }
    assert_redirected_to company_accommodation_charges_path(@company)
    assert_equal '大阪', @charge.reload.name
    assert_equal 8000, @charge.amount
  end

  test "should destroy accommodation_charge" do
    assert_difference('@company.accommodation_charges.count', -1) do
      delete :destroy, params: { company_id: @company.id, id: @charge.id }
    end
    assert_redirected_to company_accommodation_charges_path(@company)
  end

  test "should fail to create accommodation_charge" do
    assert_difference('AccommodationCharge.count', 0) do
      post :create, params: {accommodation_charge: { amount: @charge.amount, company_id: @charge.company_id, name: nil }, company_id: @company.id}
    end
    assert_template :new
  end

  test "should fail to update accommodation_charge" do
    patch :update, params: {id: @charge, accommodation_charge: { amount: @charge.amount, company_id: @charge.company_id, name: nil }, company_id: @company.id}
    assert_template :new
    assert_equal I18n.t('cant_save'), flash[:alert]
  end
end
