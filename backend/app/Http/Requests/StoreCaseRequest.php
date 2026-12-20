<?php

namespace App\Http\Requests;

use Carbon\Carbon;
use Illuminate\Foundation\Http\FormRequest;
use Illuminate\Support\Facades\DB;
use Illuminate\Validation\Rule;
use Illuminate\Validation\Validator;

class StoreCaseRequest extends FormRequest
{
    public const TZ = 'Africa/Tripoli';

    private ?bool $duplicate = null;

    // الصلاحية يتحقق منها middleware الأدوار في routes
    public function authorize(): bool
    {
        return true;
    }

    // caused_shutdown يقبل true/false أو 1/0 (الطلب multipart يرسل نصوصًا)
    protected function prepareForValidation(): void
    {
        $inc = $this->input('incident');
        if (is_array($inc) && array_key_exists('caused_shutdown', $inc)) {
            $b = filter_var($inc['caused_shutdown'], FILTER_VALIDATE_BOOLEAN, FILTER_NULL_ON_FAILURE);
            if ($b !== null) {
                $inc['caused_shutdown'] = $b;
                $this->merge(['incident' => $inc]);
            }
        }
    }

    // FR-24: بلاغ وصل قبل بنفس client_id، فلا داعي لإعادة التحقق
    public function isDuplicate(): bool
    {
        return $this->duplicate ??= is_string($this->input('client_id'))
            && DB::table('cases')->where('client_id', $this->input('client_id'))->exists();
    }

    public function rules(): array
    {
        if ($this->isDuplicate()) {
            return ['client_id' => ['required', 'uuid']];
        }

        $isInc = $this->input('case_type_code') === 'INC';
        $active = fn (string $table, string $col) => Rule::exists($table, $col)->where('is_active', true);
        $today = Carbon::today(self::TZ)->toDateString();

        $rules = [
            'client_id'               => ['required', 'uuid'],
            'case_type_code'          => ['required', 'string', $active('case_types', 'code')],
            'domain'                  => ['required', Rule::in($this->domainValues())],
            'event_date'              => ['required', 'date_format:Y-m-d'],
            'event_time'              => ['required', 'date_format:H:i'],
            'lat'                     => ['required', 'numeric', 'between:-90,90'],
            'lng'                     => ['required', 'numeric', 'between:-180,180'],
            'event_site'              => ['required', 'string', 'max:100'],
            'location'                => ['required', 'string', 'max:255'],
            'equipment'               => ['required', 'string', 'max:255'],
            'activity'                => ['required', 'string', 'max:255'],
            // قسم الحدث: عمود DEPT في سجلات الشركة
            'event_department_id'     => ['required', 'integer', $active('departments', 'id')],
            'contractor_name'         => ['required', 'string', 'max:255'],
            'title'                   => ['required', 'string', 'max:255'],
            'description'             => ['nullable', 'string', 'max:5000'],
            'immediate_action'        => ['nullable', 'string', 'max:5000'],
            'potential_outcome'       => [Rule::requiredIf(! $isInc), 'nullable', 'string', 'max:5000'],
            // اختيارية: 67% من ملاحظات سجل MCX مكتوب فيها N/A
            'golden_rule_id'          => ['nullable', 'integer', $active('golden_rules', 'id')],
            'concerned_department_id' => ['required', 'integer', $active('departments', 'id')],
            'likelihood'              => ['required', 'integer', 'between:1,5'],
            'severity'                => ['required', 'integer', 'between:1,5'],

            'photos'                  => ['nullable', 'array', 'max:5'],
            'photos.*'                => ['image', 'mimes:jpg,jpeg,png,webp', 'max:5120'],

            'actions'                 => ['nullable', 'array', 'max:20'],
            'actions.*.description'   => ['required', 'string', 'max:2000'],
            'actions.*.type'          => ['required', Rule::in(['Corrective', 'Preventive'])],
            'actions.*.department_id' => ['required', 'integer', $active('departments', 'id')],
            'actions.*.due_date'      => ['required', 'date_format:Y-m-d', 'after_or_equal:' . $today],
        ];

        if (! $isInc) {
            return $rules;
        }

        $L = config('hseq_lists');
        $type = $this->input('incident.incident_type');
        $harm = $this->input('incident.harm_type');
        $grade = $this->input('incident.grade_or_class');
        $injury = $harm === 'Injury';
        $illness = $harm === 'OccupationalIllness';
        $harmed = $injury || $illness;
        $shutdown = $this->input('incident.caused_shutdown') === true;
        // أيام العجز: إصابة LTI، أو مرض مهني «Lost Work Day Case»
        $needsDays = ($injury && $grade === 'LTI') || ($illness && $grade === 'Lost Work Day Case');

        return $rules + [
            'incident'                    => ['required', 'array'],
            'incident.incident_type'      => ['required', Rule::in($L['incident_types'])],
            'incident.estimated_qty_bbl'  => [Rule::requiredIf($type === 'Oil leak'), 'nullable', 'numeric', 'min:0'],
            'incident.spilled_material'   => [Rule::requiredIf($type === 'Environmental incident'), 'nullable', Rule::in($L['spilled_materials'])],
            'incident.gas_qty_mmscf'      => [Rule::requiredIf($type === 'Gas leak'), 'nullable', 'numeric', 'min:0'],
            'incident.harm_type'          => ['required', Rule::in(['None', 'Injury', 'OccupationalIllness'])],
            'incident.injured_category'   => [Rule::requiredIf($harmed), 'nullable', Rule::in($L['injured_categories'])],
            'incident.grade_or_class'     => [Rule::requiredIf($harmed), 'nullable', Rule::in($injury ? $L['injury_grades'] : $L['illness_classes'])],
            'incident.injury_kind'        => [Rule::requiredIf($harmed), 'nullable', Rule::in($injury ? $L['injury_kinds'] : $L['illness_kinds'])],
            'incident.lost_days'          => [Rule::requiredIf($needsDays), 'nullable', 'integer', 'min:0'],
            'incident.caused_shutdown'    => ['required', 'boolean'],
            'incident.shutdown_type'      => [Rule::requiredIf($shutdown), 'nullable', 'string', 'max:100'],
            'incident.shutdown_hours'     => [Rule::requiredIf($shutdown), 'nullable', 'numeric', 'min:0'],
            'incident.function'           => ['required', Rule::in($L['functions'])],
            'incident.immediate_cause'    => ['required', Rule::in($L['immediate_causes'])],
            'incident.cause_explanation'  => ['nullable', 'string', 'max:5000'],
        ];
    }

    // UC-45 مسار 8أ: وقت الحادث لا يكون في المستقبل (سماحية 5 دقائق لساعة الهاتف)
    public function after(): array
    {
        return [function (Validator $v) {
            if ($this->isDuplicate() || $v->errors()->hasAny(['event_date', 'event_time'])) {
                return;
            }
            $at = Carbon::parse($this->input('event_date') . ' ' . $this->input('event_time'), self::TZ);
            if ($at->greaterThan(Carbon::now(self::TZ)->addMinutes(5))) {
                $v->errors()->add('event_date', __('hseq.future_event'));
            }
        }];
    }

    // قيم المجال (Safety / Health / Environment) من تعريف العمود مباشرة
    private function domainValues(): array
    {
        $col = DB::selectOne("SHOW COLUMNS FROM cases WHERE Field = 'domain'");
        preg_match_all("/'([^']+)'/", $col->Type ?? '', $m);

        return $m[1];
    }
}