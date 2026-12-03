Shader "Water/Gerstner"
{
    Properties
    {
        _TroughColor    ("Trough Color", Color) = (0.04, 0.12, 0.25, 1)
        _CrestColor     ("Crest Color", Color) = (0.55, 0.85, 1.0, 1)
        _AmplitudeScale ("Amplitude Scale", Range(0, 2)) = 1
        _SpeedScale     ("Speed Scale", Range(0, 3)) = 1
        _WaveA ("Wave A (dir deg, steepness, length, phase)", Vector) = (0, 0.25, 20, 0)
        _WaveB ("Wave B", Vector) = (25, 0.2, 11, 1.3)
        _WaveC ("Wave C", Vector) = (-35, 0.15, 6, 2.7)
        _WaveD ("Wave D", Vector) = (70, 0.1, 3.1, 4.0)
    }

    SubShader
    {
        Tags { "RenderType"="Opaque" "RenderPipeline"="UniversalPipeline" }

        Pass
        {
            Tags { "LightMode"="UniversalForward" }

            HLSLPROGRAM
            #pragma vertex vert
            #pragma fragment frag
            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Core.hlsl"

            CBUFFER_START(UnityPerMaterial)
                half4 _TroughColor;
                half4 _CrestColor;
                float  _AmplitudeScale;
                float  _SpeedScale;
                float4 _WaveA;
                float4 _WaveB;
                float4 _WaveC;
                float4 _WaveD;
            CBUFFER_END
            
            // Height of ONE wave at horizontal position p (world xz) and time t.
            // wave = (direction in degrees, amplitude, wavelength, phase offset)
            // Displacement of ONE Gerstner wave for a vertex whose rest position is p (world space).
            // wave = (direction in degrees, steepness, wavelength, phase offset)
            float3 GerstnerWave(float4 wave, float3 p, float t)
            {
                float2 D = float2(cos(radians(wave.x)), sin(radians(wave.x)));
                float k = TWO_PI / wave.z;
                float omega = sqrt(9.81 * k) * _SpeedScale;
                float phase = k * dot(D, p.xz) - omega * t + wave.w;

                float a = wave.y / k;

                return float3(D.x * a * cos(phase),
                            a * sin(phase),
                            D.y * a * cos(phase));
            }

            struct Attributes
            {
                float4 positionOS : POSITION;
            };

            struct Varyings
            {
                float4 positionHCS : SV_POSITION;
                float  wave01      : TEXCOORD0;   // sin(phase) remapped from -1..1 to 0..1, for colouring
            };

            Varyings vert(Attributes IN)
            {
                Varyings OUT;

                float3 p0 = TransformObjectToWorld(IN.positionOS.xyz);

                float3 offset = GerstnerWave(_WaveA, p0, _Time.y)
                            + GerstnerWave(_WaveB, p0, _Time.y)
                            + GerstnerWave(_WaveC, p0, _Time.y)
                            + GerstnerWave(_WaveD, p0, _Time.y);
                offset *= _AmplitudeScale;

                float3 positionWS = p0 + offset;

                float maxHeight = (_WaveA.y * _WaveA.z + _WaveB.y * _WaveB.z
                                + _WaveC.y * _WaveC.z + _WaveD.y * _WaveD.z) / TWO_PI * _AmplitudeScale;

                OUT.positionHCS = TransformWorldToHClip(positionWS);
                OUT.wave01 = offset.y / max(maxHeight, 0.0001) * 0.5 + 0.5;
                return OUT;
            }

            half4 frag(Varyings IN) : SV_Target
            {
                return lerp(_TroughColor, _CrestColor, IN.wave01);
            }
            ENDHLSL
        }
    }
}