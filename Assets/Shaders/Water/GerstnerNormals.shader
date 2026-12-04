Shader "Water/GerstnerNormals"
{
    Properties
    {
        _WaterColor    ("Water Color", Color) = (0.05, 0.25, 0.4, 1)
        [Enum(Lit,0,Normals,1)] _View ("View", Float) = 0
        [Enum(Mesh,0,Numerical,1,Analytical,2)] _NormalMode ("Normal source", Float) = 2
        _NormalEpsilon ("Numerical epsilon", Range(0.001, 1)) = 0.05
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
            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Lighting.hlsl"

            CBUFFER_START(UnityPerMaterial)
                half4 _WaterColor;
                float _View;
                float _NormalMode; 
                float _NormalEpsilon;
                float  _AmplitudeScale;
                float  _SpeedScale;
                float4 _WaveA;
                float4 _WaveB;
                float4 _WaveC;
                float4 _WaveD;
            CBUFFER_END
            
            
            float3 GerstnerWave(float4 wave, float3 p, float t, inout float3 dT, inout float3 dB)
            {
                float2 D = float2(cos(radians(wave.x)), sin(radians(wave.x)));
                float k = TWO_PI / wave.z;
                float omega = sqrt(9.81 * k) * _SpeedScale;
                float phase = k * dot(D, p.xz) - omega * t + wave.w;

                float a = wave.y / k;

                float s = wave.y;
                float sinP = sin(phase); 
                float cosP = cos(phase);
                dT += float3(-D.x * D.x * s * sinP,  D.x * s * cosP, -D.x * D.y * s * sinP);
                dB += float3(-D.x * D.y * s * sinP,  D.y * s * cosP, -D.y * D.y * s * sinP);

                return float3(D.x * a * cos(phase),
                            a * sin(phase),
                            D.y * a * cos(phase));
            }

            float3 Displace(float3 p0, out float3 dT, out float3 dB)
            {
                dT = 0;
                dB = 0;
                float3 offset = GerstnerWave(_WaveA, p0, _Time.y, dT, dB)
                            + GerstnerWave(_WaveB, p0, _Time.y, dT, dB)
                            + GerstnerWave(_WaveC, p0, _Time.y, dT, dB)
                            + GerstnerWave(_WaveD, p0, _Time.y, dT, dB);
                return p0 + offset * _AmplitudeScale;
            }

            struct Attributes
            {
                float4 positionOS : POSITION;
                float3 normalOS   : NORMAL;
            };

            struct Varyings
            {
                float4 positionHCS : SV_POSITION;
                float3 normalWS : TEXCOORD0;  
            };

            Varyings vert(Attributes IN)
            {
                Varyings OUT;

                float3 p0 = TransformObjectToWorld(IN.positionOS.xyz);

                float3 dT, dB;
                float3 positionWS = Displace(p0, dT, dB);

                float3 normalWS;
                if (_NormalMode < 0.5)
                {
                    normalWS = TransformObjectToWorldNormal(IN.normalOS);
                }
                else if (_NormalMode < 1.5)
                {
                    float3 unusedT, unusedB;
                    float3 Px = Displace(p0 + float3(_NormalEpsilon, 0, 0), unusedT, unusedB);
                    float3 Pz = Displace(p0 + float3(0, 0, _NormalEpsilon), unusedT, unusedB);

                    float3 T = Px - positionWS;
                    float3 B = Pz - positionWS;
                    normalWS = normalize(cross(B, T));
                }
                else
                {
                    float3 T = float3(1, 0, 0) + dT * _AmplitudeScale;
                    float3 B = float3(0, 0, 1) + dB * _AmplitudeScale;
                    normalWS = normalize(cross(B, T));
                }

                OUT.positionHCS = TransformWorldToHClip(positionWS);
                OUT.normalWS = normalWS;
                return OUT;
            }

            half4 frag(Varyings IN) : SV_Target
            {
                float3 N = normalize(IN.normalWS);

                if (_View > 0.5)
                    return half4(N * 0.5 + 0.5, 1);

                Light mainLight = GetMainLight();
                float NdotL = max(dot(N, mainLight.direction), 0.0);
                float3 ambient = SampleSH(N) * _WaterColor.rgb;
                float3 diffuse = NdotL * mainLight.color * _WaterColor.rgb;
                return half4(ambient + diffuse, 1);
            }
            ENDHLSL
        }
    }
}